#!/usr/bin/env bash
# Runs the agent registered by azp-register.sh for exactly one pipeline job (--once), then
# exits, so Kubernetes finishes the pod and nothing is left for the next job (ADR-0005).
# The pod's registration is removed afterwards by the reaper (azp-reap.sh).
set -euo pipefail

agent_dir="${AZP_AGENT_DIR:-/azp/agent}"

if [[ ! -f "$agent_dir/.agent" ]]; then
  echo "error: no registered agent in $agent_dir (did the register init container run?)" >&2
  exit 1
fi

cd "$agent_dir"
# exec: the agent receives Kubernetes' stop signal directly and can finish cleanly.
exec ./run.sh --once
