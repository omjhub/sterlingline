# SterlingLine policies (Rego)

Rules every Terraform plan must pass before it can merge. `sterlingline-infra` runs them with
Conftest on the JSON of each environment's plan (`terraform show -json`), so they judge what
will actually exist, module defaults and variables included, not just the text of the code.

| ID | Rule | Why | File |
|---|---|---|---|
| SL-001 | No anonymous blob access (account and container) | Incident 2, SR-28 | `terraform/storage.rego` |
| SL-002 | Storage account keys and SAS disabled | SR-28 | `terraform/storage.rego` |
| SL-003 | Storage TLS 1.2 or newer | SR-08 | `terraform/storage.rego` |
| SL-004 | Blob versioning on | SR-28 (recovery) | `terraform/storage.rego` |
| SL-005 | Key Vault purge protection on | SR-28 (the KYC key) | `terraform/keyvault.rego` |
| SL-006 | Key Vault not open to the internet (public access off, or firewall default Deny) | SR-28 | `terraform/keyvault.rego` |
| SL-007 | UK regions only (uksouth, ukwest) | UK GDPR, sponsor bank | `terraform/governance.rego` |
| SL-008 | Tags owner, environment and data-class on every taggable resource | Ownership, data handling | `terraform/governance.rego` |
| SL-009 | KYC storage uses a customer-managed key | SR-28 | `terraform/storage.rego` |
| SL-010 | KYC storage has public network access disabled | SR-28 | `terraform/storage.rego` |

KYC storage is recognised by its tag `data-class = "kyc"` or `"kyc-dummy"`. A value
Terraform cannot show until apply is treated as failing, so an unknown never slips through.

## Why both Checkov and these policies
Checkov knows hundreds of generic best practices. These rules hold what only SterlingLine
decided: KYC data must use a customer-managed key, resources stay in the UK, and every
resource carries a data class. Checkov also reads the code, while Conftest reads the plan.

## Run locally
```
opa test policy -v                       # every rule has passing and failing tests
scripts/infra.sh dev plan
terraform -chdir=infra/envs/dev show -json stack.tfplan > /tmp/dev-plan.json
conftest test --all-namespaces --policy policy/terraform /tmp/dev-plan.json
```

## Changing a rule
A rule changes only through a reviewed pull request with its test changed in the same
commit. Weakening a rule to let a change through is itself the change a reviewer must see.
