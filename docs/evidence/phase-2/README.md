# Phase 2 evidence

One file per claim, numbered in the order the work was done. Each caption says what the
file proves. The Phase 2 exit check (`../../phase-2-exit-check.md`) points here by number.
Check that every file has a caption and every caption a file:
`scripts/check-evidence.sh docs/evidence/phase-2`.

## Step 1: kind cluster and ephemeral build agents

| File | What it proves |
|---|---|
| `01-kind-cluster.png` | The one-node `sterlingline` cluster on Kubernetes v1.36.4, with KEDA running |
| `02-pod-security-restricted.png` | `build-agents` enforces the restricted Pod Security Standard, and a root pod is refused |
| `03-pool-auto-update-off.png` | Agent auto-update is off for `sterlingline-lab`, so only a reviewed image changes the agent version |
| `04-template-agent.png` | The offline template agent keeps jobs queued while no pod runs |
| `05-buildkit-smoke.png` | An agent pod builds an image through rootless BuildKit over mutual TLS |
| `06-buildkit-network-policy.png` | A pod outside `build-agents` cannot reach BuildKit |
| `07-pods-per-job.png` | `kubectl get pods -w`: a fresh pod per pipeline job, created and finished |
| `08-pool-fresh-agents.png` | The pool's jobs ran on a different `k8s-` agent each time |
| `09-reaper.png` | The reaper removed the finished agents' registrations |
| `10-vm-agent-removed.png` | The VM agent `sterling-lab-01` is gone from the pool (R14 closed) |
