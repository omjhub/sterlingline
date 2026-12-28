"""F01 / CR-01, CR-02, CR-03: authentication and object-level authorisation."""
import base64
import json
import time
import uuid

import pytest

from tests.conftest import ATTACKER_KEY, bearer, make_token

TRANSFER = {"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 500}
PROTECTED = [
    ("get", "/api/v1/accounts"),
    ("get", "/api/v1/transfers"),
    ("get", f"/api/v1/transfers/{uuid.uuid4()}"),
    ("post", "/api/v1/transfers"),
]


# ---- Authentication: who are you? -------------------------------------------

@pytest.mark.parametrize("method,path", PROTECTED)
def test_every_route_rejects_a_missing_token(client, method, path):
    r = client.request(method, path, json=TRANSFER)
    assert r.status_code == 401
    assert r.headers["www-authenticate"] == "Bearer"


def test_rejects_a_token_that_is_not_a_jwt(client):
    r = client.post("/api/v1/transfers", json=TRANSFER, headers=bearer("not-a-token"))
    assert r.status_code == 401


def test_rejects_a_token_signed_by_another_key(client):
    forged = make_token(key=ATTACKER_KEY)
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(forged)).status_code == 401


def test_rejects_an_unsigned_token(client):
    # "alg": "none" built by hand: header.payload. with an empty signature.
    def b64(d):
        return base64.urlsafe_b64encode(json.dumps(d).encode()).rstrip(b"=").decode()

    now = int(time.time())
    unsigned = b64({"alg": "none", "typ": "JWT"}) + "." + b64({
        "iss": "http://localhost:8081/realms/sterlingline", "aud": "sterlingline-api",
        "sub": "x", "typ": "Bearer", "iat": now, "exp": now + 300, "accounts": ["ACC001"],
    }) + "."
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(unsigned)).status_code == 401


def test_rejects_an_expired_token(client):
    old = int(time.time()) - 3600
    token = make_token(iat=old, exp=old + 300)
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(token)).status_code == 401


def test_rejects_a_token_for_another_audience(client):
    token = make_token(aud="some-other-api")
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(token)).status_code == 401


def test_rejects_a_token_from_another_issuer(client):
    token = make_token(iss="https://evil.example/realms/sterlingline")
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(token)).status_code == 401


def test_rejects_an_id_token(client):
    token = make_token(typ="ID")
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(token)).status_code == 401


def test_rejects_a_token_without_expiry(client):
    token = make_token(exp=None)
    assert client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(token)).status_code == 401


# ---- Authorisation: may you touch this account? -----------------------------

def test_merchant_a_cannot_move_merchant_b_money(client, fake_db, fake_queue):
    # A perfectly valid token, but for Ashworth (ACC001), spending Pennine's ACC002.
    token = make_token(accounts=["ACC001"])
    r = client.post(
        "/api/v1/transfers",
        json={"from_account": "ACC002", "to_account": "ACC001", "amount_pence": 500},
        headers=bearer(token),
    )
    assert r.status_code == 403
    assert fake_db.calls == [] and fake_queue.pushed == []  # nothing written, nothing queued


def test_owner_can_make_a_transfer(client, fake_db, fake_queue):
    r = client.post("/api/v1/transfers", json=TRANSFER, headers=bearer(make_token(accounts=["ACC001"])))
    assert r.status_code == 202
    assert r.json()["status"] == "PENDING"
    assert len(fake_queue.pushed) == 1
    assert fake_queue.pushed[0] == ("transfers.stream", {"id": r.json()["id"]})


def test_accounts_lists_only_the_callers_accounts(client, fake_db):
    fake_db.rows = [("ACC001", "Ashworth Stores Ltd", 50000000)]
    r = client.get("/api/v1/accounts", headers=bearer(make_token(accounts=["ACC001"])))
    assert r.status_code == 200
    sql, params = fake_db.calls[0]
    assert "WHERE id = ANY(%s)" in sql and params == (["ACC001"],)


def test_transfers_lists_only_the_callers_transfers(client, fake_db):
    client.get("/api/v1/transfers", headers=bearer(make_token(accounts=["ACC002"])))
    sql, params = fake_db.calls[0]
    assert "from_account = ANY(%s) OR to_account = ANY(%s)" in sql
    assert params == (["ACC002"], ["ACC002"])


def test_recipient_does_not_see_the_failure_reason(client, fake_db):
    fake_db.rows = [(uuid.uuid4(), "ACC001", "ACC002", 500, "FAILED", "unknown account", "2026-12-27T10:00:00Z")]
    r = client.get("/api/v1/transfers", headers=bearer(make_token(accounts=["ACC002"])))
    assert r.json()[0]["reason"] is None


def test_someone_elses_transfer_looks_missing(client, fake_db):
    fake_db.rows = []  # the ownership filter in SQL matched nothing
    r = client.get(f"/api/v1/transfers/{uuid.uuid4()}", headers=bearer(make_token(accounts=["ACC003"])))
    assert r.status_code == 404
    assert "ANY(%s)" in fake_db.calls[0][0]


def test_transfer_id_must_be_a_uuid(client, fake_db):
    r = client.get("/api/v1/transfers/not-a-uuid", headers=bearer(make_token()))
    assert r.status_code == 422
    assert fake_db.calls == []
