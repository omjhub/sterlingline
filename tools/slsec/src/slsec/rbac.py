"""`slsec azure-rbac`: who holds powerful roles in the subscription.

Flags Owner, Contributor and User Access Administrator granted to people or groups, at
any scope in the subscription. Pipelines and workloads should hold those powers through
their own identities, scoped and reviewed in code (platform/azure-identity.tf); a person
or a group with them is a standing risk unless written down as an exception.
"""

from __future__ import annotations

import datetime as dt
import tomllib
from collections.abc import Iterable
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Protocol

from slsec.findings import Finding

RULES = {
    "SLS-101": "No person or group holds Owner, Contributor or User Access Administrator without a reviewed exception",
    "SLS-102": "Every exception is still within its review date",
}

PRIVILEGED_ROLES = {"Owner", "Contributor", "User Access Administrator"}
HUMAN_PRINCIPALS = {"User", "Group", "ForeignGroup"}


@dataclass(frozen=True)
class Assignment:
    principal_id: str
    principal_type: str
    role: str
    scope: str


@dataclass(frozen=True)
class Exception_:
    principal_id: str
    role: str
    scope: str
    reason: str
    review: dt.date


class AssignmentSource(Protocol):
    def assignments(self) -> Iterable[Assignment]: ...


class ExceptionsError(ValueError):
    """The exceptions file is missing a field or has a bad value."""


def load_exceptions(path: Path | None) -> list[Exception_]:
    if path is None:
        return []
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (OSError, tomllib.TOMLDecodeError) as err:
        raise ExceptionsError(f"cannot read {path}: {err}") from err

    result = []
    for i, entry in enumerate(data.get("exception", []), start=1):
        missing = [k for k in ("principal_id", "role", "scope", "reason", "review") if not entry.get(k)]
        if missing:
            raise ExceptionsError(f"{path}: exception {i} is missing {', '.join(missing)}")
        review = entry["review"]
        if isinstance(review, str):
            review = dt.date.fromisoformat(review)
        if not isinstance(review, dt.date):
            raise ExceptionsError(f"{path}: exception {i} review must be a date, e.g. 2027-02-01")
        result.append(
            Exception_(
                principal_id=entry["principal_id"].lower(),
                role=entry["role"],
                scope=entry["scope"].lower().rstrip("/"),
                reason=entry["reason"],
                review=review,
            )
        )
    return result


def review_assignments(
    assignments: Iterable[Assignment],
    exceptions: list[Exception_],
    today: dt.date,
) -> list[Finding]:
    findings: list[Finding] = []
    for a in assignments:
        if a.role not in PRIVILEGED_ROLES or a.principal_type not in HUMAN_PRINCIPALS:
            continue
        subject = f"{a.role} for {a.principal_type} {a.principal_id} at {a.scope}"
        match = next(
            (
                e
                for e in exceptions
                if e.principal_id == a.principal_id.lower()
                and e.role == a.role
                and e.scope == a.scope.lower().rstrip("/")
            ),
            None,
        )
        severity = "high" if a.scope.count("/") <= 2 else "medium"  # subscription scope is the widest
        if match is None:
            findings.append(
                Finding(
                    "SLS-101",
                    subject,
                    "a person or group holds a role that can change or grant anything in this scope; "
                    "remove it, grant a narrower role, or record an exception with a reason and review date",
                    severity=severity,
                )
            )
        elif match.review < today:
            findings.append(
                Finding(
                    "SLS-102",
                    subject,
                    f"exception expired on {match.review.isoformat()} ({match.reason}); review it and set a new date",
                    severity=severity,
                )
            )
    return findings


class AzureAssignments:
    """Reads role assignments with the Azure CLI's sign-in: `az login` on the Mac, or the
    service connection an AzureCLI@2 step signed in with. Reader is enough."""

    def __init__(self, subscription_id: str) -> None:
        # Imported here so `slsec iac-check` needs no Azure packages.
        from azure.identity import AzureCliCredential
        from azure.mgmt.authorization import AuthorizationManagementClient

        self._client: Any = AuthorizationManagementClient(AzureCliCredential(), subscription_id)
        self._role_names: dict[str, str] = {}

    def _role_name(self, role_definition_id: str) -> str:
        if role_definition_id not in self._role_names:
            definition = self._client.role_definitions.get_by_id(role_definition_id)
            self._role_names[role_definition_id] = definition.role_name
        return self._role_names[role_definition_id]

    def assignments(self) -> Iterable[Assignment]:
        for ra in self._client.role_assignments.list_for_subscription():
            yield Assignment(
                principal_id=ra.principal_id,
                principal_type=ra.principal_type or "Unknown",
                role=self._role_name(ra.role_definition_id),
                scope=ra.scope,
            )
