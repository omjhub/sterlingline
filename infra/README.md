# infra/

Terraform for SterlingLine's Azure estate. Decisions: ADR-0003.

| Folder | What | State |
|---|---|---|
| `bootstrap/` | State storage, the GBP 20 budget (imported), the import-drill resource group | HCP Terraform, workspace `sterlingline-bootstrap` (Local execution) |
| `modules/` | Reviewed, versioned modules (step 7b) | n/a |
| `envs/dev`, `staging`, `prod`, `dr` | One stack per environment (step 7b) | Azure Blob, one key per environment |

## Rules
- Always run through `scripts/infra.sh <stack> <command>`: it pins the subscription by
  name, uses the Azure CLI sign-in, and allow-lists your current IP on the state firewall.
- Plan, read the plan, then apply exactly that plan: `plan` writes `stack.tfplan`,
  `apply` applies it and deletes it.
- Apply **dev only**. Plan staging, prod and dr (ADR-0003).
- No secrets in `.tf` or `.tfvars`. `.terraform.lock.hcl` is committed.
- Checks before every pull request, from the repository root:
  `terraform fmt -check -recursive infra`, `tflint --recursive --config "$PWD/infra/.tflint.hcl" --chdir infra`,
  `checkov -d infra --framework terraform --quiet`.
