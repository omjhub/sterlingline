# Module: dns-zone

**Version:** 1.0.0 (git tag `infra/modules/dns-zone/v1.0.0`)

Private DNS zones, linked to one or more virtual networks, for private endpoints.

## Security defaults
- Auto-registration off: only private endpoints create records.

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `resource_group_name` | string | required |  |
| `zones` | list(string) | required | Private DNS zones to create, for example privatelink.blob.core.windows.net. |
| `vnet_ids` | map(string) | required | Virtual networks that resolve these zones, by a short name used in the link name. |
| `tags` | map(string) | `{}` |  |

## Outputs
`zone_ids`
