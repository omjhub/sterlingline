# Module: log-analytics

**Version:** 1.0.0 (git tag `infra/modules/log-analytics/v1.0.0`)

One Log Analytics workspace per environment, the target of every diagnostic setting.

## Security defaults
- Shared workspace keys disabled: Entra ID only.
- Daily ingestion cap (0.5 GB by default), so a noisy source cannot run up a bill.
- Retention 30 days by default, 90 for prod, dr and platform logs.

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | required | Workspace name suffix (for example sterlingline-dev). |
| `resource_group_name` | string | required |  |
| `location` | string | required |  |
| `retention_in_days` | number | `30` | How long logs are kept. 30 days is included in the price; security logs for prod are 90. |
| `daily_quota_gb` | number | `0.5` | Hard daily ingestion cap in GB, so a noisy source cannot run up a bill. -1 means no cap. |
| `tags` | map(string) | `{}` |  |

## Outputs
`id`, `workspace_id`
