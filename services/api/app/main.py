"""SterlingLine payments API: accepts transfers and queues them for the worker."""
import json
import logging
import uuid

import psycopg
import redis
from fastapi import APIRouter, FastAPI, HTTPException

from . import __version__
from .config import settings
from .payee_check import confirm_payee
from .schemas import Account, Transfer, TransferAccepted, TransferIn, TransferStatus

logging.basicConfig(
    level=settings.log_level,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
log = logging.getLogger("sterlingline.api")

app = FastAPI(title="SterlingLine API", version=__version__)
api = APIRouter(prefix="/api/v1")
queue = redis.Redis.from_url(settings.redis_url)


def db() -> psycopg.Connection:
    return psycopg.connect(settings.database_url, autocommit=True)


@app.get("/healthz", tags=["health"])
def healthz() -> dict:
    return {"status": "ok"}


@app.get("/readyz", tags=["health"])
def readyz() -> dict:
    try:
        with db() as conn:
            conn.execute("SELECT 1")
        queue.ping()
    except Exception as exc:  # noqa: BLE001
        raise HTTPException(status_code=503, detail=f"not ready: {exc}")
    return {"status": "ready"}


@api.get("/accounts", response_model=list[Account], tags=["accounts"])
def list_accounts() -> list[dict]:
    with db() as conn:
        rows = conn.execute(
            "SELECT id, owner, balance_pence FROM accounts ORDER BY id"
        ).fetchall()
    return [{"id": r[0], "owner": r[1], "balance_pence": r[2]} for r in rows]


@api.post("/transfers", status_code=202, response_model=TransferAccepted, tags=["transfers"])
def create_transfer(t: TransferIn) -> dict:
    if t.from_account == t.to_account:
        raise HTTPException(status_code=400, detail="cannot transfer to the same account")
    if settings.payee_check_enabled:
        confirm_payee(t.to_account)
    tid = str(uuid.uuid4())
    with db() as conn:
        conn.execute(
            "INSERT INTO transfers (id, from_account, to_account, amount_pence, reference, status) "
            "VALUES (%s, %s, %s, %s, %s, 'PENDING')",
            (tid, t.from_account, t.to_account, t.amount_pence, t.reference),
        )
    queue.lpush(settings.transfer_queue, json.dumps({"id": tid}))
    log.info("transfer %s queued", tid)
    return {"id": tid, "status": "PENDING"}


@api.get("/transfers", response_model=list[Transfer], tags=["transfers"])
def recent_transfers() -> list[dict]:
    with db() as conn:
        rows = conn.execute(
            "SELECT id, from_account, to_account, amount_pence, status, reason, created_at "
            "FROM transfers ORDER BY created_at DESC LIMIT 20"
        ).fetchall()
    keys = ["id", "from_account", "to_account", "amount_pence", "status", "reason", "created_at"]
    return [dict(zip(keys, (str(r[0]), *r[1:]))) for r in rows]


@api.get("/transfers/{tid}", response_model=TransferStatus, tags=["transfers"])
def get_transfer(tid: str) -> dict:
    with db() as conn:
        row = conn.execute(
            "SELECT id, status, reason FROM transfers WHERE id = %s", (tid,)
        ).fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="transfer not found")
    return {"id": str(row[0]), "status": row[1], "reason": row[2]}


app.include_router(api)
