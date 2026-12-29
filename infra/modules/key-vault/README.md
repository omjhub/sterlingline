# Module: key-vault

**Version:** 1.0.0 (git tag `infra/modules/key-vault/v1.0.0`)

Key Vault for secrets and the customer-managed keys (SR-28).

## Security defaults
- Azure RBAC only, no access policies.
- Purge protection always on; `prevent_destroy` set.
- Firewall denies all but `allowed_ips`; audit log of every access sent to Log Analytics.
- Accepted Checkov findings: CKV_AZURE_189 and CKV2_AZURE_32 (see infra/README.md).

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | required | Key Vault name: globally unique, 3 to 24 characters. |
| `resource_group_name` | string | required |  |
| `location` | string | required |  |
| `tenant_id` | string | required |  |
| `allowed_ips` | list(string) | `[]` | Public IPv4 addresses allowed through the vault firewall (the engineer's Mac). |
| `administrator_object_ids` | list(string) | `[]` | Entra object IDs given Key Vault Administrator (data plane) on this vault. |
| `log_analytics_workspace_id` | string | required | Where the vault's audit log (every read of every secret and key) is sent. |
| `soft_delete_retention_days` | number | `7` | Days a deleted vault, key or secret can be recovered. Purge protection is always on. |
| `tags` | map(string) | `{}` |  |

## Outputs
`id`, `uri`, `name`
