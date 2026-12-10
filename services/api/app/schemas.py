"""Request and response models."""
from datetime import datetime

from pydantic import BaseModel, Field


class TransferIn(BaseModel):
    from_account: str
    to_account: str
    amount_pence: int = Field(gt=0, description="Amount in pence (100 pence = 1 GBP)")
    reference: str = ""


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
