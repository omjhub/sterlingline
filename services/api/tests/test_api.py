from app.main import app
from fastapi.testclient import TestClient

client = TestClient(app)


def test_healthz():
    assert client.get("/healthz").json() == {"status": "ok"}


def test_rejects_zero_amount():
    r = client.post(
        "/api/v1/transfers",
        json={"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 0},
    )
    assert r.status_code == 422


def test_rejects_negative_amount():
    r = client.post(
        "/api/v1/transfers",
        json={"from_account": "ACC001", "to_account": "ACC002", "amount_pence": -5},
    )
    assert r.status_code == 422


def test_rejects_same_account():
    r = client.post(
        "/api/v1/transfers",
        json={"from_account": "ACC001", "to_account": "ACC001", "amount_pence": 500},
    )
    assert r.status_code == 400


def test_openapi_lists_versioned_routes():
    paths = client.get("/openapi.json").json()["paths"]
    assert "/api/v1/transfers" in paths
    assert "/api/v1/accounts" in paths
