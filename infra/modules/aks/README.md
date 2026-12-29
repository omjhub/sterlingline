# Module: aks

**Version:** 1.0.0 (git tag `infra/modules/aks/v1.0.0`)

Private AKS cluster. `enabled = false` by default: planned in every environment, applied nowhere in the lab (ADR-0003).

## Security defaults
- Private API server; local accounts disabled; Entra ID with Azure RBAC.
- Workload identity and OIDC issuer on; automatic patch upgrades.
- Azure CNI overlay with Cilium network policy; Azure Policy add-on; host encryption; ephemeral OS disks; AzureLinux nodes across three zones.
- Accepted Checkov findings: CKV_AZURE_117 and CKV_AZURE_170 (see infra/README.md).

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `enabled` | bool | `false` | Create the cluster. False in the lab's applied environment (dev) to control cost; see ADR-0003. |
| `name` | string | required | Cluster name suffix (for example sterlingline-staging). |
| `resource_group_name` | string | required |  |
| `location` | string | required |  |
| `tenant_id` | string | required |  |
| `subnet_id` | string | required | The landing zone's workloads subnet. Nodes get private IPs only. |
| `log_analytics_workspace_id` | string | required |  |
| `admin_group_object_ids` | list(string) | `[]` | Entra groups given cluster-admin through Azure RBAC. No local accounts exist. |
| `sku_tier` | string | `"Free"` | Free for non-production; Standard (financially backed API server SLA) for prod and dr. |
| `node_vm_size` | string | `"Standard_D4ds_v5"` | Must have a local temp disk of at least 64 GB for the ephemeral OS disk (the "d" sizes). |
| `node_min_count` | number | `1` |  |
| `node_max_count` | number | `3` |  |
| `tags` | map(string) | `{}` |  |

## Outputs
`id`, `oidc_issuer_url`
