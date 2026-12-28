"""CR-09 / T16 / AC-03: a replayed transfer request never pays twice."""
import hashlib
import uuid

from app.schemas import TransferIn
from tests.conftest import bearer, make_token

KEY = "test-key-aaaaaaaaaaaa"  # deliberately low-entropy so secret scanners ignore it
BODY = {"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 500, "reference": "Invoice 42"}


def fingerprint(body: dict) -> str:
    return hashlib.sha256(TransferIn(**body).model_dump_json().encode()).hexdigest()


def test_key_is_required(client, fake_db):
    r = client.post("/api/v1/transfers", json=BODY, headers={"Authorization": f"Bearer {make_token()}"})
    assert r.status_code == 422
    assert fake_db.calls == []


def test_key_must_be_well_formed(client, fake_db):
    r = client.post("/api/v1/transfers", json=BODY, headers=bearer(make_token(), "short"))
    assert r.status_code == 422


def test_first_request_creates_and_queues(client, fake_db, fake_queue):
    r = client.post("/api/v1/transfers", json=BODY, headers=bearer(make_token(), KEY))
    assert r.status_code == 202
    assert "ON CONFLICT (owner_sub, idempotency_key) DO NOTHING" in fake_db.calls[0][0]
    assert len(fake_queue.pushed) == 1


def test_replay_returns_the_original_and_does_not_pay_again(client, fake_db, fake_queue):
    original_id = uuid.uuid4()
    fake_db.script = [[], [(original_id, "COMPLETED", fingerprint(BODY))]]  # insert hit the key
    r = client.post("/api/v1/transfers", json=BODY, headers=bearer(make_token(), KEY))
    assert r.status_code == 202
    assert r.json() == {"id": str(original_id), "status": "COMPLETED"}
    assert r.headers["idempotent-replayed"] == "true"
    assert fake_queue.pushed == []  # nothing new for the worker


def test_same_key_for_a_different_payment_is_refused(client, fake_db, fake_queue):
    fake_db.script = [[], [(uuid.uuid4(), "PENDING", fingerprint(BODY))]]
    r = client.post(
        "/api/v1/transfers", json={**BODY, "amount_pence": 99_999}, headers=bearer(make_token(), KEY)
    )
    assert r.status_code == 422
    assert fake_queue.pushed == []


def test_key_is_scoped_to_the_caller(client, fake_db, fake_queue):
    token = make_token(sub="caller-a")
    client.post("/api/v1/transfers", json=BODY, headers=bearer(token, KEY))
    params = fake_db.calls[0][1]
    assert params[5] == "caller-a" and params[6] == KEY
