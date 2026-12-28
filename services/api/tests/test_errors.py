"""F11 / CR-13: errors tell the client what failed, never how the system is built."""
from tests.conftest import bearer, make_token

PAYLOAD = "<img src=x onerror=alert(1)>"


def test_readyz_hides_dependency_details(client, monkeypatch):
    def broken_db():
        raise ConnectionError('connection to server at "db-internal.prod.local" (10.0.4.7), port 5432 failed')

    monkeypatch.setattr("app.main.db", broken_db)
    r = client.get("/readyz")
    assert r.status_code == 503
    assert r.json() == {"detail": "not ready"}
    assert "db-internal" not in r.text and "10.0.4.7" not in r.text


def test_validation_error_does_not_echo_the_input(client, fake_db):
    body = {"from_account": "ACC001", "to_account": PAYLOAD, "amount_pence": 500}
    r = client.post("/api/v1/transfers", json=body, headers=bearer(make_token()))
    assert r.status_code == 422
    assert PAYLOAD not in r.text
    assert r.json()["detail"][0]["field"] == "body.to_account"
