"""Transfer worker: reads transfers from a Redis stream, runs fraud checks and moves the money.

F10 / T11: delivery is "at least once". A message is acknowledged only after the
database transaction has committed, so a crash means a retry, never a lost transfer.
Retries are safe because process() does nothing to a transfer that is no longer
PENDING, so "at least once" can never mean "paid twice".
"""
import logging
import time

import psycopg
import redis

from .config import settings
from .fraud import fraud_check, velocity_check
from .health import start_health_server


class RedisFileCredentials(redis.CredentialProvider):
    """Username and password for this service's Redis ACL user (AB#27).

    Called on every new connection, so the password is read from its secret file
    only when needed and a rotated password is picked up without a rebuild.
    """

    def get_credentials(self) -> tuple[str, str]:
        return settings.redis_username, settings.redis_password()


logging.basicConfig(
    level=settings.log_level,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
log = logging.getLogger("sterlingline.worker")


def _set_status(conn: psycopg.Connection, tid: str, status: str, reason: str | None = None) -> str:
    conn.execute("UPDATE transfers SET status = %s, reason = %s WHERE id = %s", (status, reason, tid))
    return status if reason is None else f"{status} ({reason})"


def sent_recently(conn: psycopg.Connection, account: str) -> dict[str, tuple[int, int]]:
    """Completed transfers this account sent in the last hour and 24 hours: (count, pence)."""
    row = conn.execute(
        "SELECT count(*) FILTER (WHERE created_at > now() - interval '1 hour'), "
        "COALESCE(sum(amount_pence) FILTER (WHERE created_at > now() - interval '1 hour'), 0), "
        "count(*), COALESCE(sum(amount_pence), 0) "
        "FROM transfers WHERE from_account = %s AND status = 'COMPLETED' "
        "AND created_at > now() - interval '24 hours'",
        (account,),
    ).fetchone()
    return {"1 hour": (row[0], row[1]), "24 hours": (row[2], row[3])}


def process(conn: psycopg.Connection, tid: str) -> str:
    """Settle one transfer in one database transaction and return the outcome."""
    with conn.transaction():
        row = conn.execute(
            "SELECT from_account, to_account, amount_pence, status FROM transfers "
            "WHERE id = %s FOR UPDATE",
            (tid,),
        ).fetchone()
        if not row:
            return "unknown transfer, skipped"
        src, dst, amount, status = row
        if status != "PENDING":
            # A retry of a transfer that was already settled: never pay twice (F10).
            return f"already {status}, skipped"

        # T24 / SR-12: lock both accounts in one fixed order (sorted by ID). Two opposite
        # transfers, ACC001 to ACC002 and ACC002 to ACC001, then both wait for ACC001
        # first, so neither can hold the lock the other needs (no deadlock).
        balances = {}
        for account in sorted({src, dst}):
            found = conn.execute(
                "SELECT balance_pence FROM accounts WHERE id = %s FOR UPDATE", (account,)
            ).fetchone()
            if found:
                balances[account] = found[0]
        if src not in balances or dst not in balances:
            return _set_status(conn, tid, "FAILED", "unknown account")

        reason = fraud_check(amount, settings.fraud_rule_v2_enabled) or velocity_check(
            amount, sent_recently(conn, src)
        )
        if reason:
            return _set_status(conn, tid, "BLOCKED", reason)
        if balances[src] < amount:
            return _set_status(conn, tid, "FAILED", "insufficient funds")

        conn.execute(
            "UPDATE accounts SET balance_pence = balance_pence - %s WHERE id = %s", (amount, src)
        )
        conn.execute(
            "UPDATE accounts SET balance_pence = balance_pence + %s WHERE id = %s", (amount, dst)
        )
        outcome = _set_status(conn, tid, "COMPLETED")
        if settings.chaos_pause_before_commit_s:
            log.warning(
                "CHAOS: pausing %.0fs before commit of %s", settings.chaos_pause_before_commit_s, tid
            )
            time.sleep(settings.chaos_pause_before_commit_s)
    return outcome


def ensure_group(queue: redis.Redis) -> None:
    """Create the consumer group (and the stream) once; later calls are no-ops."""
    try:
        # id "0": a new group also picks up anything already waiting in the stream.
        queue.xgroup_create(settings.transfer_stream, settings.consumer_group, id="0", mkstream=True)
    except redis.ResponseError as exc:
        if "BUSYGROUP" not in str(exc):
            raise


def handle(conn: psycopg.Connection, queue: redis.Redis, msg_id: bytes, fields: dict) -> None:
    tid = fields.get(b"id", b"").decode()
    outcome = process(conn, tid)  # raises on a database error: no ack, so it is retried
    # Only now, after the commit, tell Redis the message is done.
    queue.xack(settings.transfer_stream, settings.consumer_group, msg_id)
    queue.xdel(settings.transfer_stream, msg_id)
    log.info("transfer %s: %s", tid, outcome)


def reclaim(queue: redis.Redis, consumer: str) -> list[tuple[bytes, dict]]:
    """Take over messages another worker read but never acknowledged (it crashed)."""
    _next_id, messages, _deleted = queue.xautoclaim(
        settings.transfer_stream, settings.consumer_group, consumer,
        min_idle_time=settings.reclaim_idle_ms, start_id="0-0", count=10,
    )
    usable = []
    for msg_id, fields in messages:
        tid = fields.get(b"id", b"").decode()
        pending = queue.xpending_range(
            settings.transfer_stream, settings.consumer_group, min=msg_id, max=msg_id, count=1
        )
        deliveries = pending[0]["times_delivered"] if pending else 1
        if deliveries > settings.max_deliveries:
            # A message that keeps failing is parked for a person to look at, so it
            # cannot block the queue forever.
            queue.xadd(settings.dead_letter_stream, {"id": tid, "deliveries": deliveries})
            queue.xack(settings.transfer_stream, settings.consumer_group, msg_id)
            queue.xdel(settings.transfer_stream, msg_id)
            log.error("transfer %s moved to %s after %d deliveries",
                      tid, settings.dead_letter_stream, deliveries)
            continue
        log.warning("reclaimed transfer %s (delivery %d)", tid, deliveries)
        usable.append((msg_id, fields))
    return usable


def sweep(conn: psycopg.Connection, queue: redis.Redis) -> int:
    """CR-07: re-queue PENDING transfers that may never have reached Redis."""
    with conn.transaction():
        stale = conn.execute(
            "SELECT id FROM transfers WHERE status = 'PENDING' "
            "AND created_at < now() - make_interval(secs => %s) "
            "AND created_at > now() - interval '1 day' ORDER BY created_at LIMIT 100",
            (settings.sweep_after_s,),
        ).fetchall()
    for (tid,) in stale:
        queue.xadd(settings.transfer_stream, {"id": str(tid)})
    if stale:
        log.warning("sweep re-queued %d PENDING transfer(s)", len(stale))
    return len(stale)


def main() -> None:
    # The socket timeout must be longer than the XREADGROUP block below, or an idle
    # worker times out while Redis is still waiting for messages and keeps reconnecting.
    queue = redis.Redis.from_url(
        settings.redis_url, credential_provider=RedisFileCredentials(), socket_timeout=10
    )
    consumer = settings.worker_name

    def ready_check() -> None:
        with psycopg.connect(
            settings.database_url, password=settings.database_password(), connect_timeout=2
        ) as conn:
            conn.execute("SELECT 1")
        queue.ping()

    start_health_server(settings.health_port, ready_check)
    log.info("worker %s started (fraud_rule_v2=%s)", consumer, settings.fraud_rule_v2_enabled)
    last_sweep = 0.0
    while True:
        try:
            ensure_group(queue)
            with psycopg.connect(settings.database_url, password=settings.database_password()) as conn:
                while True:
                    for msg_id, fields in reclaim(queue, consumer):
                        handle(conn, queue, msg_id, fields)
                    batch = queue.xreadgroup(
                        settings.consumer_group, consumer, {settings.transfer_stream: ">"},
                        count=10, block=2000,  # milliseconds, well under socket_timeout
                    )
                    for _stream, entries in batch or []:
                        for msg_id, fields in entries:
                            handle(conn, queue, msg_id, fields)
                    if time.monotonic() - last_sweep > settings.sweep_interval_s:
                        sweep(conn, queue)
                        last_sweep = time.monotonic()
        except Exception as exc:  # noqa: BLE001
            log.error("worker error: %s; retrying in 3s", exc)
            time.sleep(3)


if __name__ == "__main__":
    main()
