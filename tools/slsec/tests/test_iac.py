import json

import pytest
from conftest import KEY_VAULT, KYC_ACCOUNT, KYC_CONTAINER, resource

from slsec import iac


def rules(findings):
    return sorted(f.rule for f in findings)


def test_dev_plan_passes(dev_plan):
    assert iac.check_plan(dev_plan) == []


def test_incident_2_public_container_is_found(dev_plan):
    resource(dev_plan, KYC_CONTAINER)["change"]["after"]["container_access_type"] = "blob"
    findings = iac.check_plan(dev_plan)
    assert rules(findings) == ["SLS-003"]
    assert 'container access is "blob"' in findings[0].message


def test_public_account_is_found(dev_plan):
    resource(dev_plan, KYC_ACCOUNT)["change"]["after"]["allow_nested_items_to_be_public"] = True
    assert rules(iac.check_plan(dev_plan)) == ["SLS-001"]


def test_internet_reachable_account_is_found(dev_plan):
    resource(dev_plan, KYC_ACCOUNT)["change"]["after"]["public_network_access"] = "Enabled"
    assert rules(iac.check_plan(dev_plan)) == ["SLS-001"]


def test_shared_keys_are_found(dev_plan):
    resource(dev_plan, KYC_ACCOUNT)["change"]["after"]["shared_access_key_enabled"] = True
    assert rules(iac.check_plan(dev_plan)) == ["SLS-002"]


def test_unknown_values_are_treated_as_unsafe(dev_plan):
    after = resource(dev_plan, KYC_ACCOUNT)["change"]["after"]
    del after["shared_access_key_enabled"]  # Terraform shows it as "known after apply"
    del resource(dev_plan, KYC_CONTAINER)["change"]["after"]["container_access_type"]
    findings = iac.check_plan(dev_plan)
    assert rules(findings) == ["SLS-002", "SLS-003"]
    assert any('"unknown"' in f.message for f in findings)


def test_internal_storage_may_use_keys(dev_plan):
    """The KYC rules apply only to storage tagged kyc or kyc-dummy."""
    after = resource(dev_plan, KYC_ACCOUNT)["change"]["after"]
    after["tags"]["data-class"] = "internal"
    after["shared_access_key_enabled"] = True
    resource(dev_plan, KYC_CONTAINER)["change"]["after"]["container_access_type"] = "blob"
    assert iac.check_plan(dev_plan) == []


def test_missing_data_class_is_found(dev_plan):
    del resource(dev_plan, KEY_VAULT)["change"]["after"]["tags"]["data-class"]
    findings = iac.check_plan(dev_plan)
    assert rules(findings) == ["SLS-004"]
    assert findings[0].severity == "medium"


def test_empty_or_null_tags_are_found(dev_plan):
    resource(dev_plan, KEY_VAULT)["change"]["after"]["tags"] = None
    assert rules(iac.check_plan(dev_plan)) == ["SLS-004"]


def test_unknown_data_class_is_found(dev_plan):
    resource(dev_plan, KEY_VAULT)["change"]["after"]["tags"]["data-class"] = "secret"
    findings = iac.check_plan(dev_plan)
    assert rules(findings) == ["SLS-004"]
    assert 'unknown data-class "secret"' in findings[0].message


def test_deleted_resources_are_ignored(dev_plan):
    rc = resource(dev_plan, KYC_CONTAINER)
    rc["change"] = {"actions": ["delete"], "after": None}
    assert iac.check_plan(dev_plan) == []


def test_load_plan_rejects_other_json(tmp_path):
    path = tmp_path / "not-a-plan.json"
    path.write_text(json.dumps({"hello": "world"}))
    with pytest.raises(iac.PlanError, match="not a Terraform plan"):
        iac.load_plan(path)


def test_load_plan_rejects_bad_json(tmp_path):
    path = tmp_path / "broken.json"
    path.write_text("{")
    with pytest.raises(iac.PlanError, match="cannot read"):
        iac.load_plan(path)
