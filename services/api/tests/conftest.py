"""Test fixtures: a throwaway signing key, a token factory, and fakes for Postgres and Redis.

The real verification code runs in every test. Only the key lookup is swapped:
instead of fetching Keycloak's public key over HTTP, the tests hand it the public
half of a key generated here, so tokens can be minted with any claim we want to test.
"""
import os
import time
import uuid

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa

# Settings are read at import time, so set them before the app is imported.
ISSUER = "https://localhost/realms/sterlingline"
AUDIENCE = "sterlingline-api"
os.environ.setdefault("OIDC_ISSUER", ISSUER)
os.environ.setdefault("OIDC_AUDIENCE", AUDIENCE)
os.environ.setdefault("OIDC_JWKS_URL", "http://keycloak.invalid/certs")
os.environ.setdefault("ALLOWED_HOSTS", "localhost,sterlingline.local,testserver")  # TestClient host

from fastapi.testclient import TestClient  # noqa: E402

from app import auth, main  # noqa: E402

REALM_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)
ATTACKER_KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)


class _FakeJWK:
    def __init__(self, key):
        self.key = key


class _FakeJWKSClient:
    """Stands in for PyJWKClient: always returns the realm's public key."""

    def get_signing_key_from_jwt(self, token):
        return _FakeJWK(REALM_KEY.public_key())


def make_token(accounts=("ACC001",), key=None, algorithm="RS256", **overrides) -> str:
    now = int(time.time())
    claims = {
        "iss": ISSUER,
        "aud": AUDIENCE,
        "sub": str(uuid.uuid4()),
        "azp": "merchant-ashworth",
        "typ": "Bearer",
        "iat": now,
        "exp": now + 300,
        "accounts": list(accounts),
    }
    claims.update(overrides)
    claims = {k: v for k, v in claims.items() if v is not None}
    return jwt.encode(claims, key or REALM_KEY, algorithm=algorithm, headers={"kid": "test"})


def bearer(token: str, idempotency_key: str | None = None) -> dict:
    # A fresh Idempotency-Key by default, so every test request is a new payment.
    return {"Authorization": f"Bearer {token}", "Idempotency-Key": idempotency_key or uuid.uuid4().hex}


class FakeCursor:
    def __init__(self, rows):
        self._rows = rows

    def fetchall(self):
        return self._rows

    def fetchone(self):
        return self._rows[0] if self._rows else None


class FakeDB:
    """Records every query so tests can check what the API asked the database."""

    def __init__(self):
        self.calls = []
        self.rows = []
        self.script = []  # optional: one list of rows per query, in order

    def __call__(self):
        return self

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def execute(self, sql, params=None):
        self.calls.append((sql, params))
        if self.script:
            return FakeCursor(self.script.pop(0))
        if "RETURNING" in sql:
            return FakeCursor([(params[0],)])  # insert succeeded: a new row
        return FakeCursor(self.rows)


class FakeQueue:
    def __init__(self):
        self.pushed = []

    def xadd(self, name, fields):
        self.pushed.append((name, fields))


@pytest.fixture
def fake_db(monkeypatch):
    db = FakeDB()
    monkeypatch.setattr(main, "db", db)
    return db


@pytest.fixture
def fake_queue(monkeypatch):
    q = FakeQueue()
    monkeypatch.setattr(main, "queue", q)
    return q


@pytest.fixture(autouse=True)
def fake_jwks(monkeypatch):
    monkeypatch.setattr(auth, "jwks_client", _FakeJWKSClient())


@pytest.fixture
def client():
    return TestClient(main.app)
