"""F10, T24, CR-07: acknowledge after commit, retries never pay twice, fixed lock order."""
from contextlib import contextmanager

import pytest

from worker import main as w


class FakeConn:
    """Answers the worker's SQL from simple dicts and records every statement."""

    def __init__(self, transfer, balances):
        self.transfer = transfer  # (from, to, amount, status) or None
        self.balances = dict(balances)
        self.sql = []
        self.committed = False
        self.history = (0, 0, 0, 0)  # sent in last hour (count, pence), last 24 hours (count, pence)

    @contextmanager
    def transaction(self):
        yield
        self.committed = True

    def execute(self, sql, params=()):
        self.sql.append((" ".join(sql.split()), params))
        rows = []
        if sql.startswith("SELECT from_account"):
            rows = [self.transfer] if self.transfer else []
        elif sql.startswith("SELECT balance_pence"):
            acc = params[0]
            rows = [(self.balances[acc],)] if acc in self.balances else []
        elif sql.startswith("SELECT count(*)"):
            rows = [self.history]
        return type("Cursor", (), {"fetchone": lambda _s: rows[0] if rows else None})()

    def locked_accounts(self):
        return [p[0] for s, p in self.sql if s.startswith("SELECT balance_pence")]


class FakeQueue:
    def __init__(self):
        self.acked, self.deleted, self.added = [], [], []

    def xack(self, stream, group, msg_id):
        self.acked.append(msg_id)

    def xdel(self, stream, msg_id):
        self.deleted.append(msg_id)

    def xadd(self, stream, fields):
        self.added.append((stream, fields))


@pytest.mark.parametrize("src,dst", [("ACC001", "ACC002"), ("ACC002", "ACC001")])
def test_accounts_are_locked_in_sorted_order_whatever_the_direction(src, dst):
    conn = FakeConn((src, dst, 500, "PENDING"), {"ACC001": 10_000, "ACC002": 10_000})
    assert w.process(conn, "t1") == "COMPLETED"
    assert conn.locked_accounts() == ["ACC001", "ACC002"]


def test_a_retry_of_a_completed_transfer_does_not_pay_again():
    conn = FakeConn(("ACC001", "ACC002", 500, "COMPLETED"), {"ACC001": 10_000, "ACC002": 10_000})
    assert w.process(conn, "t1") == "already COMPLETED, skipped"
    assert not any(s.startswith("UPDATE accounts") for s, _ in conn.sql)


def test_insufficient_funds_fails_without_moving_money():
    conn = FakeConn(("ACC001", "ACC002", 500, "PENDING"), {"ACC001": 100, "ACC002": 0})
    assert w.process(conn, "t1") == "FAILED (insufficient funds)"
    assert not any(s.startswith("UPDATE accounts") for s, _ in conn.sql)


def test_message_is_acknowledged_only_after_processing_succeeds(monkeypatch):
    q = FakeQueue()
    monkeypatch.setattr(w, "process", lambda conn, tid: "COMPLETED")
    w.handle(None, q, b"1-0", {b"id": b"t1"})
    assert q.acked == [b"1-0"] and q.deleted == [b"1-0"]


def test_a_database_error_leaves_the_message_unacknowledged(monkeypatch):
    q = FakeQueue()

    def boom(conn, tid):
        raise RuntimeError("database went away")

    monkeypatch.setattr(w, "process", boom)
    with pytest.raises(RuntimeError):
        w.handle(None, q, b"1-0", {b"id": b"t1"})
    assert q.acked == []  # stays pending, so another worker reclaims it after 60 seconds


class ReclaimQueue(FakeQueue):
    def __init__(self, deliveries):
        super().__init__()
        self.deliveries = deliveries

    def xautoclaim(self, *args, **kwargs):
        return [b"0-0", [(b"1-0", {b"id": b"t1"})], []]

    def xpending_range(self, *args, **kwargs):
        return [{"message_id": b"1-0", "times_delivered": self.deliveries}]


def test_reclaimed_message_is_retried():
    q = ReclaimQueue(deliveries=2)
    assert w.reclaim(q, "worker-b") == [(b"1-0", {b"id": b"t1"})]


def test_a_message_that_keeps_failing_is_parked_in_the_dead_letter_stream():
    q = ReclaimQueue(deliveries=w.settings.max_deliveries + 1)
    assert w.reclaim(q, "worker-b") == []
    assert q.added == [("transfers.dead", {"id": "t1", "deliveries": w.settings.max_deliveries + 1})]
    assert q.acked == [b"1-0"]


def test_velocity_blocks_a_split_payment_and_moves_no_money():
    conn = FakeConn(("ACC001", "ACC002", 2_400_000, "PENDING"), {"ACC001": 50_000_000, "ACC002": 0})
    conn.history = (10, 24_000_000, 10, 24_000_000)  # ten GBP 24,000 transfers already this hour
    assert w.process(conn, "t11") == "BLOCKED (velocity: more than GBP 250,000 in 1 hour)"
    assert not any(s.startswith("UPDATE accounts") for s, _ in conn.sql)
