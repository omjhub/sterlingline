"""F12 / CR-05, CR-06: allow-list validation on the transfer request."""
import pytest

from tests.conftest import bearer, make_token

GOOD = {"from_account": "ACC001", "to_account": "ACC002", "amount_pence": 500, "reference": "Invoice 42"}


@pytest.mark.parametrize(
    "change",
    [
        {"amount_pence": 0},
        {"amount_pence": -5},
        {"amount_pence": 25_000_001},              # above the single-transfer limit
        {"amount_pence": 9_223_372_036_854_775_808},  # above BIGINT: used to cause a 500
        {"amount_pence": 500.0},                   # floats are never money
        {"amount_pence": "500"},
        {"amount_pence": True},
        {"to_account": "<img src=x onerror=alert(1)>"},  # the Phase 0 XSS payload
        {"to_account": "ACC0001"},
        {"to_account": "acc002"},
        {"to_account": ""},
        {"reference": "x" * 141},
        {"reference": "line\nbreak"},
        {"reference": "caf\u00e9"},                     # outside printable ASCII
        {"status": "COMPLETED"},                   # unknown field: refused, not ignored
    ],
)
def test_rejects_bad_input(client, fake_db, change):
    r = client.post("/api/v1/transfers", json={**GOOD, **change}, headers=bearer(make_token()))
    assert r.status_code == 422
    assert fake_db.calls == []


@pytest.mark.parametrize(
    "change",
    [{}, {"amount_pence": 1}, {"amount_pence": 25_000_000}, {"reference": "x" * 140}, {"reference": ""}],
)
def test_accepts_good_input(client, fake_db, fake_queue, change):
    r = client.post("/api/v1/transfers", json={**GOOD, **change}, headers=bearer(make_token()))
    assert r.status_code == 202
