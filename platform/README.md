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

Azure DevOps PAT scopes: Project and Team (Read, write and manage); Build (Read and
execute); Agent Pools (Read); Service Connections (Read and query); Pipeline Resources
(Use and manage); Work Items (Read).
