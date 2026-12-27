from tests.conftest import bearer, make_token

TRANSFER = {"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 500}


def test_healthz_needs_no_token(client):
    assert client.get("/healthz").json() == {"status": "ok"}


def test_rejects_zero_amount(client):
    r = client.post("/api/v1/transfers", json={**TRANSFER, "amount_pence": 0}, headers=bearer(make_token()))
    assert r.status_code == 422


def test_rejects_negative_amount(client):
    r = client.post("/api/v1/transfers", json={**TRANSFER, "amount_pence": -5}, headers=bearer(make_token()))
    assert r.status_code == 422


def test_rejects_same_account(client):
    r = client.post("/api/v1/transfers", json={**TRANSFER, "to_account": "ACC001"}, headers=bearer(make_token()))
    assert r.status_code == 400


def test_openapi_lists_versioned_routes(client):
    paths = client.get("/openapi.json").json()["paths"]
    assert "/api/v1/transfers" in paths
    assert "/api/v1/accounts" in paths
