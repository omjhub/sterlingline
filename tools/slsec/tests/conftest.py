import copy
import json
from pathlib import Path

import pytest

FIXTURES = Path(__file__).parent / "fixtures"


@pytest.fixture
def dev_plan() -> dict:
    """A plan shaped like the real dev plan, with every SterlingLine rule met."""
    return copy.deepcopy(json.loads((FIXTURES / "dev-plan.json").read_text()))


def resource(plan: dict, address: str) -> dict:
    return next(rc for rc in plan["resource_changes"] if rc["address"] == address)


KYC_ACCOUNT = "module.kyc_bucket.azurerm_storage_account.this"
KYC_CONTAINER = "module.kyc_bucket.azurerm_storage_container.this"
KEY_VAULT = "module.key_vault.azurerm_key_vault.this"
