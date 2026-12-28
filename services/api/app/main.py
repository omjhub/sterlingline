"""SterlingLine payments API: accepts transfers and queues them for the worker."""
import hashlib
import logging
import uuid
from typing import Annotated

import psycopg
import redis
from fastapi import APIRouter, Depends, FastAPI, Header, HTTPException, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from fastapi.responses import JSONResponse

from . import __version__
from .auth import Caller, require_caller
from .config import settings
from .payee_check import confirm_payee
from .schemas import Account, Transfer, TransferAccepted, TransferIn, TransferStatus


class RedisFileCredentials(redis.CredentialProvider):
    """Username and password for this service's Redis ACL user (AB#27).

    Called on every new connection, so the password is read from its secret file
    only when needed and a rotated password is picked up without a rebuild.
    """

    def get_credentials(self) -> tuple[str, str]:
        return settings.redis_username, settings.redis_password()

logging.basicConfig(
    level=settings.log_level,
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
log = logging.getLogger("sterlingline.api")

app = FastAPI(title="SterlingLine API", version=__version__)
# CR-20: reject requests whose Host header is not one of ours, so a forged host can
# never end up in a link or redirect the API builds. nginx enforces the same list.
app.add_middleware(
    TrustedHostMiddleware,
    allowed_hosts=[h.strip() for h in settings.allowed_hosts.split(",") if h.strip()],
)
api = APIRouter(prefix="/api/v1")
queue = redis.Redis.from_url(
    settings.redis_url, credential_provider=RedisFileCredentials()
)

# 16 to 64 URL-safe characters; a UUID fits. Scoped per caller, so two merchants
# can never collide or probe each other's keys.
IDEMPOTENCY_KEY = r"^[A-Za-z0-9_-]{16,64}$"


def db() -> psycopg.Connection:
    return psycopg.connect(
        settings.database_url, password=settings.database_password(), autocommit=True
    )


@app.get("/healthz", tags=["health"])
def healthz() -> dict:
    return {"status": "ok"}


@app.get("/readyz", tags=["health"])
def readyz() -> dict:
    try:
        with db() as conn:
            conn.execute("SELECT 1")
        queue.ping()
    except Exception:  # noqa: BLE001
        # Details (hostnames, ports, driver errors) go to the log, never the client (F11).
        log.exception("readiness check failed")
        raise HTTPException(status_code=503, detail="not ready")
    return {"status": "ready"}


@app.exception_handler(RequestValidationError)
async def validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
    # FastAPI's default 422 echoes the submitted value back ("input"). Return only
    # which field failed and why, so a payload is never reflected (F11, SR-05).
    errors = [{"field": ".".join(str(p) for p in e["loc"]), "error": e["msg"]} for e in exc.errors()]
    return JSONResponse(status_code=422, content={"detail": errors})


@api.get("/accounts", response_model=list[Account], tags=["accounts"])
def list_accounts(caller: Caller = Depends(require_caller)) -> list[dict]:
    # Only the caller's own accounts (CR-02, T15).
    with db() as conn:
        rows = conn.execute(
            "SELECT id, owner, balance_pence FROM accounts WHERE id = ANY(%s) ORDER BY id",
            (sorted(caller.accounts),),
        ).fetchall()
    return [{"id": r[0], "owner": r[1], "balance_pence": r[2]} for r in rows]


@api.post("/transfers", status_code=202, response_model=TransferAccepted, tags=["transfers"])
def create_transfer(
    t: TransferIn,
    response: Response,
    idempotency_key: Annotated[str, Header(pattern=IDEMPOTENCY_KEY)],
    caller: Caller = Depends(require_caller),
) -> dict:
    # Object-level authorisation: a caller may only move money out of its own
    # accounts (CR-02, AC-02). A valid token for another merchant is not enough.
    if not caller.owns(t.from_account):
        log.warning("caller %s denied transfer from %s", caller.client_id, t.from_account)
        raise HTTPException(status_code=403, detail="not permitted for this account")
    if t.from_account == t.to_account:
        raise HTTPException(status_code=400, detail="cannot transfer to the same account")
    if settings.payee_check_enabled:
        confirm_payee(t.to_account)
    tid = str(uuid.uuid4())
    # Fingerprint of the request, so a key reused for a different payment is caught.
    request_hash = hashlib.sha256(t.model_dump_json().encode()).hexdigest()
    with db() as conn:
        created = conn.execute(
            "INSERT INTO transfers (id, from_account, to_account, amount_pence, reference, status, "
            "owner_sub, idempotency_key, request_hash) "
            "VALUES (%s, %s, %s, %s, %s, 'PENDING', %s, %s, %s) "
            "ON CONFLICT (owner_sub, idempotency_key) DO NOTHING RETURNING id",
            (tid, t.from_account, t.to_account, t.amount_pence, t.reference,
             caller.subject, idempotency_key, request_hash),
        ).fetchone()
        if created is None:
            # Seen this key before: return the original transfer, never a second one.
            original = conn.execute(
                "SELECT id, status, request_hash FROM transfers "
                "WHERE owner_sub = %s AND idempotency_key = %s",
                (caller.subject, idempotency_key),
            ).fetchone()
            if original[2] != request_hash:
                raise HTTPException(
                    status_code=422, detail="Idempotency-Key already used for a different request"
                )
            log.info("transfer %s replayed by %s; not queued again", original[0], caller.client_id)
            response.headers["Idempotent-Replayed"] = "true"
            return {"id": str(original[0]), "status": original[1]}
    try:
        # F10: a stream keeps the message until a worker acknowledges it.
        queue.xadd(settings.transfer_stream, {"id": tid})
    except redis.RedisError:
        # CR-07: the transfer is already saved, so it is not lost. The worker's sweep
        # re-queues PENDING transfers that never reached the stream.
        log.error("transfer %s saved but not queued; the worker sweep will pick it up", tid)
        return {"id": tid, "status": "PENDING"}
    log.info("transfer %s queued by %s (%s)", tid, caller.client_id, caller.subject)
    return {"id": tid, "status": "PENDING"}


@api.get("/transfers", response_model=list[Transfer], tags=["transfers"])
def recent_transfers(caller: Caller = Depends(require_caller)) -> list[dict]:
    # Only transfers into or out of the caller's accounts (CR-02, AC-10).
    mine = sorted(caller.accounts)
    with db() as conn:
        rows = conn.execute(
            "SELECT id, from_account, to_account, amount_pence, status, reason, created_at "
            "FROM transfers WHERE from_account = ANY(%s) OR to_account = ANY(%s) "
            "ORDER BY created_at DESC LIMIT 20",
            (mine, mine),
        ).fetchall()
    keys = ["id", "from_account", "to_account", "amount_pence", "status", "reason", "created_at"]
    out = []
    for r in rows:
        item = dict(zip(keys, (str(r[0]), *r[1:])))
        if not caller.owns(item["from_account"]):
            item["reason"] = None  # failure reasons go to the sender only (P05)
        out.append(item)
    return out


@api.get("/transfers/{tid}", response_model=TransferStatus, tags=["transfers"])
def get_transfer(tid: uuid.UUID, caller: Caller = Depends(require_caller)) -> dict:
    # Someone else's transfer looks exactly like a missing one: 404, not 403,
    # so the response does not confirm that the ID exists (CR-03).
    mine = sorted(caller.accounts)
    with db() as conn:
        row = conn.execute(
            "SELECT id, status, reason, from_account FROM transfers "
            "WHERE id = %s AND (from_account = ANY(%s) OR to_account = ANY(%s))",
            (str(tid), mine, mine),
        ).fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="transfer not found")
    reason = row[2] if caller.owns(row[3]) else None
    return {"id": str(row[0]), "status": row[1], "reason": reason}


app.include_router(api)
