import datetime as dt

import pytest

from slsec import rbac

SUB = "/subscriptions/59d9f5a6-9c6a-4632-a44d-776ce061e51a"
RG = f"{SUB}/resourceGroups/rg-sterlingline-dev"
PERSON = "11111111-1111-1111-1111-111111111111"
GROUP = "22222222-2222-2222-2222-222222222222"
PIPELINE = "33333333-3333-3333-3333-333333333333"
TODAY = dt.date(2027, 1, 2)


def test_person_owner_at_subscription_is_high():
    findings = rbac.review_assignments([rbac.Assignment(PERSON, "User", "Owner", SUB)], [], TODAY)
    assert [f.rule for f in findings] == ["SLS-101"]
    assert findings[0].severity == "high"


def test_group_contributor_on_resource_group_is_medium():
    findings = rbac.review_assignments([rbac.Assignment(GROUP, "Group", "Contributor", RG)], [], TODAY)
    assert [(f.rule, f.severity) for f in findings] == [("SLS-101", "medium")]


def test_pipeline_identities_and_narrow_roles_pass():
    assignments = [
        rbac.Assignment(PIPELINE, "ServicePrincipal", "Contributor", RG),  # reviewed in platform/
        rbac.Assignment(PERSON, "User", "Reader", SUB),
        rbac.Assignment(PERSON, "User", "Key Vault Administrator", RG),
    ]
    assert rbac.review_assignments(assignments, [], TODAY) == []


def test_exception_within_review_date_passes():
    exc = rbac.Exception_(PERSON, "Owner", SUB.lower(), "subscription owner", dt.date(2027, 2, 1))
    assignment = rbac.Assignment(PERSON.upper(), "User", "Owner", SUB + "/")
    assert rbac.review_assignments([assignment], [exc], TODAY) == []


def test_expired_exception_is_found():
    exc = rbac.Exception_(PERSON, "Owner", SUB.lower(), "subscription owner", dt.date(2027, 1, 1))
    findings = rbac.review_assignments([rbac.Assignment(PERSON, "User", "Owner", SUB)], [exc], TODAY)
    assert [f.rule for f in findings] == ["SLS-102"]
    assert "expired on 2027-01-01" in findings[0].message


def test_exception_for_another_role_does_not_cover(tmp_path):
    exc = rbac.Exception_(PERSON, "Contributor", SUB.lower(), "x", dt.date(2027, 2, 1))
    findings = rbac.review_assignments([rbac.Assignment(PERSON, "User", "Owner", SUB)], [exc], TODAY)
    assert [f.rule for f in findings] == ["SLS-101"]


def test_load_exceptions(tmp_path):
    path = tmp_path / "exceptions.toml"
    path.write_text(
        f"""
[[exception]]
principal_id = "{PERSON.upper()}"
role = "Owner"
scope = "{SUB}/"
reason = "subscription owner"
review = 2027-02-01
"""
    )
    [exc] = rbac.load_exceptions(path)
    assert exc.principal_id == PERSON
    assert exc.scope == SUB.lower()
    assert exc.review == dt.date(2027, 2, 1)


def test_load_exceptions_accepts_string_dates(tmp_path):
    path = tmp_path / "exceptions.toml"
    path.write_text(
        f'[[exception]]\nprincipal_id = "{PERSON}"\nrole = "Owner"\nscope = "{SUB}"\nreason = "r"\nreview = "2027-02-01"\n'
    )
    assert rbac.load_exceptions(path)[0].review == dt.date(2027, 2, 1)


def test_load_exceptions_rejects_missing_reason(tmp_path):
    path = tmp_path / "exceptions.toml"
    path.write_text(f'[[exception]]\nprincipal_id = "{PERSON}"\nrole = "Owner"\nscope = "{SUB}"\nreview = 2027-02-01\n')
    with pytest.raises(rbac.ExceptionsError, match="missing reason"):
        rbac.load_exceptions(path)


def test_load_exceptions_rejects_bad_review(tmp_path):
    path = tmp_path / "exceptions.toml"
    path.write_text(f'[[exception]]\nprincipal_id = "{PERSON}"\nrole = "Owner"\nscope = "{SUB}"\nreason = "r"\nreview = 5\n')
    with pytest.raises(rbac.ExceptionsError, match="must be a date"):
        rbac.load_exceptions(path)


def test_load_exceptions_rejects_bad_toml(tmp_path):
    path = tmp_path / "exceptions.toml"
    path.write_text("[[exception")
    with pytest.raises(rbac.ExceptionsError, match="cannot read"):
        rbac.load_exceptions(path)


def test_no_exceptions_file():
    assert rbac.load_exceptions(None) == []


class FakeDefinition:
    def __init__(self, role_name):
        self.role_name = role_name


class FakeAssignment:
    def __init__(self, principal_id, principal_type, role_definition_id, scope):
        self.principal_id = principal_id
        self.principal_type = principal_type
        self.role_definition_id = role_definition_id
        self.scope = scope


class FakeClient:
    """Stands in for AuthorizationManagementClient."""

    def __init__(self):
        self.lookups = 0
        owner = f"{SUB}/providers/Microsoft.Authorization/roleDefinitions/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"
        self.role_assignments = type(
            "RA",
            (),
            {
                "list_for_subscription": lambda _self: [
                    FakeAssignment(PERSON, "User", owner, SUB),
                    FakeAssignment(GROUP, None, owner, RG),
                ]
            },
        )()
        client = self

        class RD:
            def get_by_id(self, role_definition_id):
                client.lookups += 1
                return FakeDefinition("Owner")

        self.role_definitions = RD()


def test_azure_assignments_maps_and_caches_role_names(monkeypatch):
    fake = FakeClient()
    source = rbac.AzureAssignments.__new__(rbac.AzureAssignments)
    source._client = fake
    source._role_names = {}
    result = list(source.assignments())
    assert result[0] == rbac.Assignment(PERSON, "User", "Owner", SUB)
    assert result[1].principal_type == "Unknown"
    assert fake.lookups == 1  # the role name is looked up once, then cached
