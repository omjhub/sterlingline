# infra/

Terraform for SterlingLine's Azure estate. Decisions: ADR-0003.

| Folder | What | State |
|---|---|---|
| `bootstrap/` | State storage, the GBP 20 budget (imported), the import-drill resource group | HCP Terraform, workspace `sterlingline-bootstrap` (Local execution) |
| `modules/` | Reviewed, versioned modules: `landing-zone`, `log-analytics`, `key-vault`, `dns-zone`, `aks`, `k8s-namespace`, `storage-bucket` (v2.0.0). Each has a README and a git tag. | n/a |
| `envs/dev`, `staging`, `prod`, `dr` | One stack per environment, calling the modules | Azure Blob, one key per environment |

## Rules
- Always run through `scripts/infra.sh <stack> <command>`: it pins the subscription by
  name, uses the Azure CLI sign-in, and allow-lists your current IP on the state firewall.
- Plan, read the plan, then apply exactly that plan: `plan` writes `stack.tfplan`,
  `apply` applies it and deletes it.
- Apply **dev only**. Plan staging, prod and dr (ADR-0003).
- From Step 8, dev is applied by `sterlingline-infra` after merge and approval (ADR-0004).
  Local applies are for break-glass only, and the next pipeline plan must show no changes.
- No secrets in `.tf` or `.tfvars`. Each environment's `terraform.tfvars` holds only the
  Key Vault administrators' object IDs. `.terraform.lock.hcl` is committed with hashes for
  darwin_arm64, linux_arm64 and linux_amd64.
- The pipeline runs these on every pull request; run them yourself first, from the
  repository root: `terraform fmt -check -recursive infra`,
  `tflint --recursive --config "$PWD/infra/.tflint.hcl" --chdir infra`,
  `checkov -d infra --framework terraform --quiet`, `opa test policy`.
- Every plan must pass the policies in `policy/terraform` (SL-001 to SL-010).

## Environments

| Env | Region | Network | State | AKS | Log retention | Applied in the lab |
|---|---|---|---|---|---|---|
| dev | UK South | 10.10.0.0/16 | non-prod, `dev.tfstate` | off | 30 days | yes |
| staging | UK South | 10.20.0.0/16 | non-prod, `staging.tfstate` | planned (Free tier) | 30 days | plan only |
| prod | UK South | 10.30.0.0/16 | prod, `prod.tfstate` | planned (Standard tier) | 90 days | plan only |
| dr | UK West | 10.40.0.0/16 | prod, `dr.tfstate` | planned (Standard tier) | 90 days | plan only |

## Accepted Checkov findings

Every exception is a `#checkov:skip` comment on the resource, with its reason. Summary:

| Check | Where | Reason |
|---|---|---|
| CKV_AZURE_59, CKV2_AZURE_33 | state accounts | Reached from the Mac and the lab agent; firewall denies all but allowed IPs (ADR-0003) |
| CKV2_AZURE_1 | state accounts | A CMK would sit in a vault whose state lives here; infrastructure encryption instead (ADR-0003) |
| CKV_AZURE_33 | state accounts | Queue service not used |
| CKV2_AZURE_21 | state containers | Blob reads, writes and deletes go to Log Analytics by diagnostic setting; Checkov only recognises legacy Storage Analytics |
| CKV_AZURE_189, CKV2_AZURE_32 | Key Vault | Reached from the Mac; firewall denies all but allowed IPs. Private endpoint when workloads run in Azure |
| CKV_AZURE_59 | KYC bucket | Public access *is* disabled with `public_network_access = "Disabled"`, the azurerm 5.x argument; Checkov 3.4.20 still checks only the deprecated one |
| CKV_AZURE_33, CKV2_AZURE_21, CKV_AZURE_112 | KYC bucket | No queues; logging by diagnostic setting; software key in dev only to save cost (prod default RSA-HSM) |
| CKV_AZURE_117 | AKS | Host encryption on; CMK disk encryption set with the Phase 3 cluster build |
| CKV_AZURE_170 | AKS | Paid SLA tier for prod and dr; Free for dev and staging by decision |

## Tearing down dev
`prevent_destroy` protects the Key Vault (it will hold the KYC encryption key). To remove dev
completely, first take the vault out of Terraform's protection on purpose, in a reviewed change.
