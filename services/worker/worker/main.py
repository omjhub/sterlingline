"""Transfer worker: pulls queued transfers, runs fraud checks and moves the money."""
import json
import logging
import time

import psycopg
import redis

from .config import settings
from .fraud import fraud_check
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


def process(conn: psycopg.Connection, tid: str) -> None:
    with conn.transaction():
        row = conn.execute(
            "SELECT from_account, to_account, amount_pence, status FROM transfers "
            "WHERE id = %s FOR UPDATE",
            (tid,),
        ).fetchone()
        if not row or row[3] != "PENDING":
            return
        src, dst, amount, _ = row
        reason = fraud_check(amount, settings.fraud_rule_v2_enabled)
        if reason:
            conn.execute(
                "UPDATE transfers SET status = 'BLOCKED', reason = %s WHERE id = %s", (reason, tid)
            )
            return
        bal = conn.execute(
            "SELECT balance_pence FROM accounts WHERE id = %s FOR UPDATE", (src,)
        ).fetchone()
        dest = conn.execute("SELECT id FROM accounts WHERE id = %s FOR UPDATE", (dst,)).fetchone()
        if not bal or not dest:
            conn.execute(
                "UPDATE transfers SET status = 'FAILED', reason = 'unknown account' WHERE id = %s",
                (tid,),
            )
            return
        if bal[0] < amount:
            conn.execute(
                "UPDATE transfers SET status = 'FAILED', reason = 'insufficient funds' WHERE id = %s",
                (tid,),
            )
            return
        conn.execute(
            "UPDATE accounts SET balance_pence = balance_pence - %s WHERE id = %s", (amount, src)
        )
        conn.execute(
            "UPDATE accounts SET balance_pence = balance_pence + %s WHERE id = %s", (amount, dst)
        )
        conn.execute("UPDATE transfers SET status = 'COMPLETED' WHERE id = %s", (tid,))


def main() -> None:
    queue = redis.Redis.from_url(
        settings.redis_url, credential_provider=RedisFileCredentials()
    )

    def ready_check() -> None:
        with psycopg.connect(
            settings.database_url, password=settings.database_password(), connect_timeout=2
        ) as conn:
            conn.execute("SELECT 1")
        queue.ping()

    start_health_server(settings.health_port, ready_check)
    log.info("worker started (fraud_rule_v2=%s)", settings.fraud_rule_v2_enabled)
    while True:
        try:
            with psycopg.connect(settings.database_url, password=settings.database_password()) as conn:
                while True:
                    item = queue.brpop(settings.transfer_queue, timeout=5)
                    if item:
                        tid = json.loads(item[1])["id"]
                        process(conn, tid)
                        log.info("processed transfer %s", tid)
        except Exception as exc:  # noqa: BLE001
            log.error("worker error: %s; retrying in 3s", exc)
            time.sleep(3)


if __name__ == "__main__":
    main()
