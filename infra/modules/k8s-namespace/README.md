# Module: k8s-namespace

**Version:** 1.0.0 (git tag `infra/modules/k8s-namespace/v1.0.0`)

A Kubernetes namespace with secure defaults, for use once a cluster exists (Phase 3).

## Security defaults
- Pod Security Admission `restricted` (enforce, audit, warn).
- Resource quota and default container limits.
- Default-deny network policy for ingress and egress, except DNS to kube-system (SR-16).

## Inputs
| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | required | Namespace name (for example payments). |
| `team` | string | required | Owning team, recorded as a label. |
| `cpu_limit` | string | `"4"` | Total CPU limit for the namespace. |
| `memory_limit` | string | `"8Gi"` | Total memory limit for the namespace. |

## Outputs
`name`
