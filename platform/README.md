# platform/

Terraform code for the delivery platform: the GitHub repository and its rules, and the
Azure DevOps project, pipeline settings and pipelines. See ADR-0001.

## Rules
- Change this code only through a pull request. After merge, run `scripts/platform.sh plan`,
  read the plan, then `scripts/platform.sh apply`.
- Never put a secret in a `.tf` or `.tfvars` file. Credentials come from the GitHub CLI
  sign-in and the macOS Keychain (see `scripts/platform.sh`).
- State is stored in HCP Terraform (organisation `sterlingline`, workspace
  `sterlingline-platform`, execution mode Local): encrypted at rest, locked during runs,
  every version kept. No state file exists in this folder.
- Plan files (`*.tfplan`) are never committed; the script deletes them after apply.
- `.terraform.lock.hcl` is committed: it pins provider versions and checksums.

## Credentials needed
| What | How | Lifetime |
|---|---|---|
| GitHub | `gh auth login` (browser sign-in) | Until you sign out |
| Azure DevOps | PAT in Keychain item `sterlingline-azdo-pat` | 7 days |
| HCP Terraform | API token in Keychain item `sterlingline-hcp-token` | 30 days |
| Azure | `az login`; subscription "Subscription 1" chosen by name | Azure CLI session |

Azure DevOps PAT scopes: Project and Team (Read, write and manage); Build (Read and
execute); Agent Pools (Read); Service Connections (Read, query and manage); Environment
(Read and manage); Variable Groups (Read, create and manage); Pipeline Resources (Use and
manage); Graph (Read); Identity (Read); Work Items (Read, write and manage), which changing
the Risk work item form needs (Step 9).

## What the pipelines may do (Step 8)
| Identity / service connection | Azure roles | Can be used by |
|---|---|---|
| `sc-sterlingline-<env>-plan` (dev, staging, prod, dr) | Reader on the subscription; Storage Blob Data Reader on `<env>.tfstate` only (ABAC condition); dev also Key Vault Reader on `rg-sterlingline-dev` | `sterlingline-infra` (all), `sterlingline-drift` (dev) |
| `sc-sterlingline-dev-apply` | Reader on the subscription; Contributor and Key Vault Crypto Officer on `rg-sterlingline-dev`; Storage Blob Data Contributor on `dev.tfstate` only; Role Based Access Control Administrator on `rg-sterlingline-dev`, limited to granting Key Vault Administrator and Key Vault Crypto Service Encryption User | `sterlingline-infra`, main branch only, after approval on `sterlingline-dev` |

No identity has a secret: each trusts one service connection through a federated
credential. Staging, prod and dr get apply identities when the lab applies them (ADR-0003).

## Pipelines (Step 8 and 9)
| Pipeline | File | Runs | Required check |
|---|---|---|---|
| `sterlingline-ci` | `azure-pipelines/ci.yml` | every pull request and main | yes |
| `sterlingline-infra` | `azure-pipelines/infra.yml` | every pull request and main (heavy jobs only when infra, policy or slsec change) | yes |
| `sterlingline-drift` | `azure-pipelines/drift.yml` | nightly, 19:00 UTC | no |
| `sterlingline-slsec` | `azure-pipelines/slsec.yml` | only when `tools/slsec/` changes | no: path-filtered checks cannot be required |

The Risk work item form shows its fields in a "Risk assessment" group (`boards.tf`, Step 9).
