#!/usr/bin/env bash
# Loads the two Azure DevOps tokens the build agents need from the macOS Keychain into the
# lab cluster (ADR-0005). The tokens travel Keychain -> kubectl through a pipe: never on a
# command line, in shell history or in a file.
#   azp-register   Agent Pools: Read & manage   registration (init container) and reaper
#   azp-keda-read  Agent Pools: Read            KEDA reading the job queue
# Store each token once (it asks for the value, nothing is echoed):
#   security add-generic-password -U -a "$USER" -s sterlingline-agent-register-pat -w
#   security add-generic-password -U -a "$USER" -s sterlingline-agent-read-pat -w
# Rotation: create the new token, store it with the same command, run this script again.
set -euo pipefail

CONTEXT="kind-sterlingline"
NS="build-agents"
k() { kubectl --context "$CONTEXT" "$@"; }

k get namespace "$NS" >/dev/null \
  || { echo "Create the namespace first: kubectl apply -k lab/agent/k8s"; exit 1; }

load() {  # load KEYCHAIN_SERVICE SECRET_NAME
  if ! security find-generic-password -a "$USER" -s "$1" >/dev/null 2>&1; then
    echo "Keychain item $1 not found. Store it with:"
    echo "  security add-generic-password -U -a \"\$USER\" -s $1 -w"
    exit 1
  fi
  # tr removes the newline the Keychain adds: a token with a trailing newline is refused.
  security find-generic-password -a "$USER" -s "$1" -w | tr -d '\r\n' \
    | k -n "$NS" create secret generic "$2" --from-file=token=/dev/stdin \
        --dry-run=client -o yaml \
    | k apply -f -
}

load sterlingline-agent-register-pat azp-register
load sterlingline-agent-read-pat azp-keda-read
echo "Secrets azp-register and azp-keda-read are up to date in $NS."
