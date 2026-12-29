# Module: landing-zone

**Version:** 1.0.0 (git tag `infra/modules/landing-zone/v1.0.0`)

Resource group, virtual network, a workloads subnet (/20) and a private-endpoints subnet (/24), each with an NSG.

## Security defaults
- No public IPs; implicit outbound internet access is off on every subnet (SR-15).
- Every subnet has an NSG with an explicit deny of inbound internet traffic.
- UK regions only (data residency).

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | required | Environment name, used in every resource name (for example sterlingline-dev). |
| `location` | string | required | Azure region. SterlingLine keeps data in the UK. |
| `address_space` | string | required | The virtual network's /16, unique per environment so networks can be peered later. |
| `tags` | map(string) | `{}` | Tags on every resource. |

## Outputs
`resource_group_name`, `resource_group_id`, `location`, `vnet_id`, `subnet_ids`
