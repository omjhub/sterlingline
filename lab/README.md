# SterlingLine lab

Everything that runs on the engineer's Mac besides the app stack (`docker-compose.yml`).

| Folder | What it is |
|---|---|
| `kind-config.yaml` | The one-node kind cluster `sterlingline` (ADR-0005) |
| `keda/` | KEDA Helm values: starts one agent pod per queued pipeline job |
| `agent/` | The build agent image, its scripts, tests and Kubernetes manifests (`agent/k8s/`) |
| `buildkit/` | Rootless BuildKit, the only place images are built; `smoke/` proves it works |
| `pki/` | Public SterlingLine CA certificates (keys are never here) |
| `keycloak/` | The Keycloak realm for sign-in |

## Bring the cluster up

```
scripts/lab-cluster.sh create          # kind cluster and KEDA
scripts/lab-cluster.sh image           # build the agent image, load it into the node
scripts/lab-cluster.sh apply           # BuildKit and agent manifests
scripts/issue-buildkit-certs.sh        # BuildKit mutual TLS certificates (CA password)
scripts/lab-agent-secrets.sh           # Azure DevOps tokens from the Keychain
kubectl apply -f lab/agent/k8s/template-job.yaml   # once per pool
scripts/lab-cluster.sh status
```

## Memory (16 GB Mac, Docker Desktop at 10 GB)

| Part | Typical | Limit |
|---|---|---|
| App stack (Compose) | 1.5 GB | |
| kind node (Kubernetes itself) | 1 GB | |
| KEDA | 0.2 GB | 0.8 GB |
| BuildKit | 0.5 GB | 2 GB |
| Agent pod, while a job runs (up to 2) | 1 GB each | 2 GB each |

Stop the cluster when you are not using it: `docker stop sterlingline-control-plane`
(and `docker start` it again). Pipelines wait in the queue meanwhile.

## Rotation

| Secret | Lifetime | Renew with |
|---|---|---|
| BuildKit certificates | 90 days | `scripts/issue-buildkit-certs.sh` |
| Azure DevOps tokens | 30 days | new token in Azure DevOps, store in Keychain, `scripts/lab-agent-secrets.sh` |
