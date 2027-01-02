#!/usr/bin/env bash
# Registers one agent in the pool. Runs in the pod's init container, before the agent
# container starts (ADR-0005):
#   1. copies the agent into the pod's empty work volume (/azp/agent);
#   2. registers it with the registration token.
# The token file is mounted into this container only. The agent container, where pipeline
# code runs, never has it, so a pull request cannot read it or register agents of its own.
# After registration the agent signs in with its own key, created here and kept in the
# work volume, which is deleted with the pod.
#
# Also used once, with AZP_AGENT_NAME=sterlingline-template, to register the offline
# template agent that keeps jobs queued while no pod is running (lab/agent/k8s/template-job.yaml).
set -euo pipefail

: "${AZP_URL:?AZP_URL is not set}"
: "${AZP_POOL:?AZP_POOL is not set}"
: "${AZP_AGENT_NAME:?AZP_AGENT_NAME is not set}"
: "${AZP_TOKEN_FILE:?AZP_TOKEN_FILE is not set}"
agent_home="${AZP_AGENT_HOME:-/opt/azp-agent}"
agent_dir="${AZP_AGENT_DIR:-/azp/agent}"

if [[ ! -s "$AZP_TOKEN_FILE" ]]; then
  echo "error: registration token file $AZP_TOKEN_FILE is missing or empty" >&2
  exit 1
fi

echo "Copying agent into $agent_dir"
# -R, not -a: the volume's top folder belongs to Kubernetes, and a non-root user may not
# copy the image folder's times and owner onto it. File modes (the executable bits) are kept.
cp -R "$agent_home/." "$agent_dir/"
cd "$agent_dir"

echo "Registering $AZP_AGENT_NAME in pool $AZP_POOL"
# The token is passed to config.sh in an environment variable of that one process, not on
# its command line, which every process in the container can read.
VSTS_AGENT_INPUT_TOKEN="$(cat "$AZP_TOKEN_FILE")" ./config.sh --unattended \
  --url "$AZP_URL" \
  --auth pat \
  --pool "$AZP_POOL" \
  --agent "$AZP_AGENT_NAME" \
  --work "$agent_dir/_work" \
  --replace \
  --acceptTeeEula

echo "Registered $AZP_AGENT_NAME"
