"""F10 / CR-07: transfers go to a Redis stream, and a Redis outage does not lose them."""
import redis

from tests.conftest import bearer, make_token

BODY = {"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 500}


def test_transfer_is_added_to_the_stream(client, fake_db, fake_queue):
    r = client.post("/api/v1/transfers", json=BODY, headers=bearer(make_token()))
    assert r.status_code == 202
    assert fake_queue.pushed == [("transfers.stream", {"id": r.json()["id"]})]


def test_redis_down_still_accepts_a_saved_transfer(client, fake_db, monkeypatch, caplog):
    class DownQueue:
        def xadd(self, *args, **kwargs):
            raise redis.ConnectionError("redis unreachable")

    monkeypatch.setattr("app.main.queue", DownQueue())
    r = client.post("/api/v1/transfers", json=BODY, headers=bearer(make_token()))
    # The row was written first, so the transfer exists; the worker sweep will queue it.
    assert r.status_code == 202 and r.json()["status"] == "PENDING"
    assert "INSERT INTO transfers" in fake_db.calls[0][0]
    assert "saved but not queued" in caplog.text
