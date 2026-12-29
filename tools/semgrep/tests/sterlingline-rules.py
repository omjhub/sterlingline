# Test cases for tools/semgrep/sterlingline-rules.yml. Lines after "ruleid:" must match,
# lines after "ok:" must not. Run: see tools/semgrep/README.md.

from fastapi import APIRouter, Depends

from app.auth import Caller, require_caller

api = APIRouter(prefix="/api/v1")


# ruleid: sterlingline-api-route-without-auth
@api.get("/accounts/{account_id}/statement")
def statement_without_auth(account_id: str):
    return {"account": account_id}


# ok: sterlingline-api-route-without-auth
@api.get("/accounts")
def accounts(caller: Caller = Depends(require_caller)):
    return caller.accounts


# ruleid: sterlingline-api-route-without-auth
@api.post("/transfers")
def transfer_without_auth(body: dict):
    return body


# ok: sterlingline-api-route-without-auth
@api.post("/transfers/{tid}/cancel")
def cancel(tid: str, caller: Caller = Depends(require_caller)):
    return {"cancelled": tid, "by": caller.client_id}


def confirm_payee(account_id): ...


def bad(t):
    # ruleid: sterlingline-payee-check-result-ignored
    confirm_payee(t.to_account)


def good(t):
    # ok: sterlingline-payee-check-result-ignored
    result = confirm_payee(t.to_account)
    if result != "MATCH":
        raise ValueError("payee does not match")


def good_inline(t):
    # ok: sterlingline-payee-check-result-ignored
    if confirm_payee(t.to_account) != "MATCH":
        raise ValueError("payee does not match")
