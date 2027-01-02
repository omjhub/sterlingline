"""Command line: `slsec iac-check` and `slsec azure-rbac`.

Exit codes: 0 no findings, 1 findings, 2 the input could not be read.
"""

from __future__ import annotations

import argparse
import datetime as dt
import sys
from pathlib import Path

from slsec import __version__, iac, rbac
from slsec.findings import to_junit, to_text


def _report(findings, checked: str, suite: str, rules: dict[str, str], junit: Path | None) -> int:
    print(to_text(findings, checked))
    if junit is not None:
        junit.write_text(to_junit(findings, suite, rules), encoding="utf-8")
    return 1 if findings else 0


def cmd_iac_check(args: argparse.Namespace) -> int:
    try:
        plan = iac.load_plan(args.plan)
    except iac.PlanError as err:
        print(f"slsec: {err}", file=sys.stderr)
        return 2
    findings = iac.check_plan(plan)
    return _report(findings, f"{args.plan}", "slsec iac-check", iac.RULES, args.junit)


def cmd_azure_rbac(args: argparse.Namespace, source: rbac.AssignmentSource | None = None) -> int:
    try:
        exceptions = rbac.load_exceptions(args.exceptions)
    except rbac.ExceptionsError as err:
        print(f"slsec: {err}", file=sys.stderr)
        return 2
    source = source or rbac.AzureAssignments(args.subscription)
    today = args.today or dt.date.today()
    findings = rbac.review_assignments(source.assignments(), exceptions, today)
    return _report(findings, f"subscription {args.subscription}", "slsec azure-rbac", rbac.RULES, args.junit)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="slsec", description=__doc__.splitlines()[0])
    parser.add_argument("--version", action="version", version=f"slsec {__version__}")
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("iac-check", help="check a Terraform plan (terraform show -json) against SterlingLine rules")
    p.add_argument("plan", type=Path, help="plan JSON file")
    p.add_argument("--junit", type=Path, help="also write JUnit XML here")
    p.set_defaults(func=cmd_iac_check)

    p = sub.add_parser("azure-rbac", help="flag Owner, Contributor or User Access Administrator held by people or groups")
    p.add_argument("--subscription", required=True, help="subscription ID")
    p.add_argument("--exceptions", type=Path, help="TOML file of reviewed exceptions")
    p.add_argument("--junit", type=Path, help="also write JUnit XML here")
    p.add_argument("--today", type=dt.date.fromisoformat, help=argparse.SUPPRESS)  # for tests
    p.set_defaults(func=cmd_azure_rbac)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    return args.func(args)
