# ADR-0005: Ephemeral build agents on a one-node kind cluster

| | |
|---|---|
| Status | Accepted |
| Date | 2027-01-02 |
| Deciders | Omajuwa Okotie (OO) |
| Work items | Phase 2 epic, AB#31 (risk R14) |

## Context

Since Phase 0 every pipeline job has run on one long-lived Multipass VM (`sterling-lab`,
agent `sterling-lab-01`). Its agent user can use `sudo` (R14, T32), and anything a job
leaves behind (files, caches, a planted binary, a stolen credential) is there for the next
job, including `main` jobs that hold the apply identity. Phase 2 also needs somewhere to
build container images without a Docker socket or root.

The lab runs on a MacBook Air with 16 GB of memory and about 28 GB of free disk. Phase 0
planned a 5-node kind cluster; with Harbor, DefectDojo and build pods beside the app stack
that does not fit.

## Decision

1. **One single-node kind cluster** (`lab/kind-config.yaml`) inside Docker Desktop, given
   10 GB. Node image Kubernetes v1.36.4 from kind v0.33.0, pinned by digest: KEDA 2.21 is
   tested with Kubernetes 1.34 to 1.36, so not the v1.37.0 default.
2. **One pod per pipeline job.** KEDA 2.21.2 watches pool `sterlingline-lab` and starts a
   Kubernetes Job for each queued pipeline job (`lab/agent/k8s/scaledjob.yaml`, at most 2 at
   once). The pod registers a new agent, runs one job (`run.sh --once`) and finishes. Its
   work volume is an emptyDir, deleted with the pod.
3. **The registration token never reaches pipeline code.** Registering needs an Azure
   DevOps token with Agent Pools: Read & manage. It is mounted only into the pod's init
   container, which registers the agent into the shared work volume and exits. The agent
   container, where pipeline code runs, has no token and no Kubernetes API token. Pods do
   not deregister themselves (that would need the token again); a CronJob reaper removes
   registrations of finished agents (`k8s-` prefix, offline, no job, older than 15
   minutes). KEDA reads the queue with a second, read-only token.
4. **An offline template agent** (`sterlingline-template`) stays registered, because Azure
   DevOps fails a job at once if its pool has no agents at all.
5. **Restricted Pod Security** is enforced in `build-agents`: uid 10001, no privilege
   escalation, no capabilities, default seccomp profile. No ingress to agent pods.
6. **Images are built by rootless BuildKit**, a separate Deployment in namespace
   `buildkit`, reachable only from agent pods (network policy) over mutual TLS with
   certificates from the SterlingLine Issuing CA. It runs as uid 1000 without privileges,
   but needs seccomp and AppArmor set to Unconfined to create user namespaces, so its
   namespace enforces `privileged` with `restricted` warnings and audit. This is the
   upstream rootless example, and the one exception to restricted in the lab.
7. **A pinned, verified agent image** (`lab/agent/Dockerfile`): Ubuntu 24.04 by digest,
   agent 5.282.0 (the release Azure DevOps Services runs, not a pre-release) checked
   against its published SHA-256, the Azure CLI from Microsoft's signed repository, and the
   pipeline tools preinstalled by `tools/ci/install-tools.sh` with the same hashes. The
   image is loaded into the node and used with `imagePullPolicy: Never`, so a look-alike
   image on a public registry can never be pulled. It moves to Harbor in Step 2.
8. **Agent auto-update is off** for the pool (Organization settings, Agent pools,
   `sterlingline-lab`, Settings): an agent updating itself in the middle of a one-job pod
   would fail the job. The version changes only by rebuilding the image in a reviewed pull
   request. Security baselines recommend auto-update on, which is right for long-lived
   agents; here the image is the update path, and Renovate (Step 6) opens the pull
   request when a new agent release is marked Latest. The pool is organisation-level,
   outside the project-scoped `platform/` code, so this one setting is manual and shown
   in the evidence.
9. **The Multipass VM and its agent are removed** once pipelines pass on pods. R14 closes.

## Consequences

- No job can affect the next one, and no job runs with `sudo`. R14 is closed; T32 is
  mitigated.
- Each job starts from a clean copy of the image, so it takes a few seconds to start.
  Pipeline tools are already in the image; a tool version changed in `tools/ci` but not yet
  baked in is downloaded and checked at run time, as before.
- Two Azure DevOps tokens live in the cluster as Kubernetes secrets, created from the
  macOS Keychain by `scripts/lab-agent-secrets.sh`, 30-day expiry. A stolen registration
  token would let an attacker register an agent in the pool and receive jobs, so it is
  kept out of every container that runs pipeline code. It moves to OpenBao in Phase 3.
  Recorded as a new risk at the end of Phase 2.
- Outbound traffic from agent pods is not restricted yet: pipelines reach GitHub, PyPI,
  HashiCorp and Azure. An egress allowlist by DNS name is planned with Cilium in Phase 3.
- kind's single node has no high availability; if Docker Desktop stops, pipelines queue
  until it is back (the template agent keeps them waiting rather than failing).

## Alternatives considered

- **Keep the VM, remove sudo.** Fixes R14 but not persistence between jobs.
- **Docker socket in the agent pod** (Microsoft's documented Kubernetes example). Any job
  would be root on the node. Rejected.
- **Kaniko.** Archived by Google in 2025; BuildKit is maintained and supports rootless.
- **actions-runner-controller style operators for Azure Pipelines.** Community projects;
  KEDA's scaler is maintained by Microsoft and the KEDA project.
- **Microsoft-hosted agents.** Would remove the lab agent entirely, but Phase 2 needs
  in-cluster builds into a private Harbor and the free grant is limited.
