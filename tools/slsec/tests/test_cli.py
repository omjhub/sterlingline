import json
import runpy
import sys
import xml.etree.ElementTree as ET

import pytest

from conftest import FIXTURES, KYC_CONTAINER, resource

from slsec import cli, rbac

SUB_ID = "59d9f5a6-9c6a-4632-a44d-776ce061e51a"
SUB = f"/subscriptions/{SUB_ID}"
PERSON = "11111111-1111-1111-1111-111111111111"


def test_iac_check_clean_plan_exits_0(capsys):
    assert cli.main(["iac-check", str(FIXTURES / "dev-plan.json")]) == 0
    assert "no findings" in capsys.readouterr().out


def test_iac_check_findings_exit_1_and_write_junit(tmp_path, dev_plan, capsys):
    resource(dev_plan, KYC_CONTAINER)["change"]["after"]["container_access_type"] = "blob"
    plan = tmp_path / "plan.json"
    plan.write_text(json.dumps(dev_plan))
    junit = tmp_path / "slsec-junit.xml"

    assert cli.main(["iac-check", str(plan), "--junit", str(junit)]) == 1
    assert "SLS-003 [high]" in capsys.readouterr().out

    suite = ET.parse(junit).getroot()
    assert suite.get("tests") == "4"  # one test case per rule
    assert suite.get("failures") == "1"


def test_iac_check_bad_input_exits_2(tmp_path, capsys):
    path = tmp_path / "x.json"
    path.write_text("[]")
    assert cli.main(["iac-check", str(path)]) == 2
    assert "not a Terraform plan" in capsys.readouterr().err


class FakeSource:
    def __init__(self, assignments):
        self._assignments = assignments

    def assignments(self):
        return self._assignments


def test_azure_rbac_with_exception_exits_0(tmp_path, capsys):
    exceptions = tmp_path / "rbac-exceptions.toml"
    exceptions.write_text(
        f'[[exception]]\nprincipal_id = "{PERSON}"\nrole = "Owner"\nscope = "{SUB}"\nreason = "owner"\nreview = 2027-02-01\n'
    )
    args = cli.build_parser().parse_args(
        ["azure-rbac", "--subscription", SUB_ID, "--exceptions", str(exceptions), "--today", "2027-01-02"]
    )
    source = FakeSource([rbac.Assignment(PERSON, "User", "Owner", SUB)])
    assert cli.cmd_azure_rbac(args, source) == 0
    assert "no findings" in capsys.readouterr().out


def test_azure_rbac_finding_exits_1(capsys):
    args = cli.build_parser().parse_args(["azure-rbac", "--subscription", SUB_ID, "--today", "2027-01-02"])
    source = FakeSource([rbac.Assignment(PERSON, "User", "Owner", SUB)])
    assert cli.cmd_azure_rbac(args, source) == 1
    assert "SLS-101" in capsys.readouterr().out


def test_azure_rbac_bad_exceptions_exit_2(tmp_path, capsys):
    bad = tmp_path / "bad.toml"
    bad.write_text("[[exception]]\nrole = 'Owner'\n")
    args = cli.build_parser().parse_args(["azure-rbac", "--subscription", SUB_ID, "--exceptions", str(bad)])
    assert cli.cmd_azure_rbac(args, FakeSource([])) == 2
    assert "missing" in capsys.readouterr().err


def test_python_dash_m_runs_the_cli(monkeypatch, capsys):
    """The pipeline runs `python -m slsec`; make sure that entry point works."""
    monkeypatch.setattr(sys, "argv", ["slsec", "iac-check", str(FIXTURES / "dev-plan.json")])
    with pytest.raises(SystemExit) as exit_info:
        runpy.run_module("slsec", run_name="__main__")
    assert exit_info.value.code == 0
    assert "no findings" in capsys.readouterr().out
