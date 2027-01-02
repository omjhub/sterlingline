"""`slsec iac-check`: SterlingLine rules for a Terraform plan (`terraform show -json`).

These rules run next to Conftest in sterlingline-infra. They overlap on purpose for the
KYC bucket (two engines, one written by us), and add what only SterlingLine decided:
which data classes exist, and that every container of a KYC account is private.
"""

from __future__ import annotations

import json
from collections.abc import Iterator
from pathlib import Path
from typing import Any

from slsec.findings import Finding

RULES = {
    "SLS-001": "KYC storage is not reachable anonymously or from the internet",
    "SLS-002": "KYC storage allows Entra ID only (no account keys or SAS)",
    "SLS-003": "Every container in a KYC storage account is private",
    "SLS-004": "Every taggable resource has a known data-class",
}

# The data classes SterlingLine uses (docs/security/dpia-kyc.md). Anything else is a typo
# or a new class that needs a decision first.
DATA_CLASSES = {"public", "internal", "confidential", "kyc", "kyc-dummy"}
KYC_CLASSES = {"kyc", "kyc-dummy"}

# A value Terraform cannot show until apply is treated as unsafe, so unknowns never pass.
UNKNOWN = object()


class PlanError(ValueError):
    """The input is not a Terraform plan in JSON form."""


def load_plan(path: Path) -> dict[str, Any]:
    try:
        plan = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as err:
        raise PlanError(f"cannot read {path}: {err}") from err
    if not isinstance(plan, dict) or "resource_changes" not in plan:
        raise PlanError(f"{path} is not a Terraform plan (no resource_changes); use `terraform show -json`")
    return plan


def planned_resources(plan: dict[str, Any]) -> Iterator[dict[str, Any]]:
    """Managed resources that will exist after the plan (not deleted, not data sources)."""
    for rc in plan.get("resource_changes") or []:
        if rc.get("mode") != "managed":
            continue
        change = rc.get("change") or {}
        if change.get("actions") == ["delete"] or change.get("after") is None:
            continue
        yield rc


def after(rc: dict[str, Any], key: str) -> Any:
    return (rc["change"].get("after") or {}).get(key, UNKNOWN)


def module_of(rc: dict[str, Any]) -> str:
    """The module a resource is in, e.g. `module.kyc_bucket`, or "" for the root module."""
    return rc.get("module_address", "")


def data_class(rc: dict[str, Any]) -> Any:
    tags = after(rc, "tags")
    if not isinstance(tags, dict):
        return UNKNOWN
    return tags.get("data-class", UNKNOWN)


def check_plan(plan: dict[str, Any]) -> list[Finding]:
    findings: list[Finding] = []
    resources = list(planned_resources(plan))

    kyc_accounts = [
        rc for rc in resources if rc.get("type") == "azurerm_storage_account" and data_class(rc) in KYC_CLASSES
    ]
    kyc_modules = {module_of(rc) for rc in kyc_accounts}

    for rc in kyc_accounts:
        address = rc["address"]
        if after(rc, "allow_nested_items_to_be_public") is not False:
            findings.append(
                Finding("SLS-001", address, "anonymous blob access is allowed; set allow_nested_items_to_be_public = false")
            )
        if after(rc, "public_network_access") != "Disabled":
            findings.append(
                Finding("SLS-001", address, 'reachable from the internet; set public_network_access = "Disabled"')
            )
        if after(rc, "shared_access_key_enabled") is not False:
            findings.append(
                Finding("SLS-002", address, "account keys and SAS are enabled; set shared_access_key_enabled = false")
            )

    for rc in resources:
        if rc.get("type") == "azurerm_storage_container" and module_of(rc) in kyc_modules:
            access = after(rc, "container_access_type")
            if access != "private":
                shown = "unknown" if access is UNKNOWN else access
                findings.append(
                    Finding(
                        "SLS-003",
                        rc["address"],
                        f'container access is "{shown}" in a KYC storage account; set container_access_type = "private"',
                    )
                )

        if "tags" in (rc["change"].get("after") or {}):
            value = data_class(rc)
            if value is UNKNOWN or value == "":
                findings.append(Finding("SLS-004", rc["address"], "no data-class tag", severity="medium"))
            elif value not in DATA_CLASSES:
                known = ", ".join(sorted(DATA_CLASSES))
                findings.append(
                    Finding("SLS-004", rc["address"], f'unknown data-class "{value}"; use one of: {known}', severity="medium")
                )

    return findings
