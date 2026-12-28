"""Request and response models."""
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, StrictInt

# Allow lists, not block lists (F12, SR-03, SR-10). Anything that does not match is
# rejected with 422 before it reaches the database, the queue or a browser.
ACCOUNT_ID = r"^ACC[0-9]{3}$"
PRINTABLE_ASCII = r"^[\x20-\x7E]*$"
MAX_TRANSFER_PENCE = 25_000_000  # GBP 250,000, the same limit the worker's fraud check uses


class TransferIn(BaseModel):
    # Unknown fields such as "status" or "id" are refused, not silently ignored.
    model_config = ConfigDict(extra="forbid")

    from_account: str = Field(pattern=ACCOUNT_ID, max_length=6)
    to_account: str = Field(pattern=ACCOUNT_ID, max_length=6)
    # StrictInt: 500 is accepted; "500", 500.0 and true are not. Money is never a float.
    amount_pence: StrictInt = Field(
        ge=1, le=MAX_TRANSFER_PENCE, description="Amount in pence (100 pence = 1 GBP)"
    )
    reference: str = Field(default="", max_length=140, pattern=PRINTABLE_ASCII)


class TransferAccepted(BaseModel):
    id: str
    status: str


class Account(BaseModel):
    id: str
    owner: str
    balance_pence: int


class Transfer(BaseModel):
    id: str
    from_account: str
    to_account: str
    amount_pence: int
    status: str
    reason: str | None = None
    created_at: datetime


class TransferStatus(BaseModel):
    id: str
    status: str
    reason: str | None = None
