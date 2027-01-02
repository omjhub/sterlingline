#!/usr/bin/env bash
# The SterlingLine lab cluster (ADR-0005), rebuilt the same way every time.
#   scripts/lab-cluster.sh create   kind cluster and KEDA (safe to run again)
#   scripts/lab-cluster.sh image    build the agent image and load it into the node
#   scripts/lab-cluster.sh apply    BuildKit and build agent manifests
#   scripts/lab-cluster.sh status   what is running
#   scripts/lab-cluster.sh delete   delete the whole cluster (asks first)
# Secrets are separate and never in Git: scripts/issue-buildkit-certs.sh and
# scripts/lab-agent-secrets.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER="sterlingline"
CONTEXT="kind-$CLUSTER"
KIND_VERSION="0.33.0"
KEDA_CHART_VERSION="2.21.2"
AGENT_IMAGE="sterlingline/azp-agent:5.282.0-1"
k() { kubectl --context "$CONTEXT" "$@"; }

cluster_exists() { grep -qx "$CLUSTER" <<<"$(kind get clusters 2>/dev/null)"; }

create() {
  local v
  v="$(kind version | awk '{print $2}')"
  [[ "$v" == "v$KIND_VERSION" ]] || { echo "kind $v found, v$KIND_VERSION expected (brew upgrade kind)"; exit 1; }
  if cluster_exists; then
    echo "Cluster $CLUSTER exists"
  else
    kind create cluster --config lab/kind-config.yaml
  fi
  helm repo add kedacore https://kedacore.github.io/charts --force-update >/dev/null
  helm repo update kedacore >/dev/null
  helm upgrade --install keda kedacore/keda --version "$KEDA_CHART_VERSION" \
    --kube-context "$CONTEXT" --namespace keda --create-namespace \
    --values lab/keda/values.yaml --wait --timeout 5m
  k -n keda get pods
}

image() {
  docker build -f lab/agent/Dockerfile -t "$AGENT_IMAGE" .
  kind load docker-image "$AGENT_IMAGE" --name "$CLUSTER"
  docker image ls "$AGENT_IMAGE"
}

apply() {
  # One agent image everywhere: refuse to apply if a manifest names another tag.
  local other
  other="$(grep -rhoE 'sterlingline/azp-agent:[^[:space:]"]+' lab/agent/k8s lab/buildkit/smoke | sort -u | grep -vx "$AGENT_IMAGE" || true)"
  [[ -z "$other" ]] || { echo "Manifests name another agent image: $other (expected $AGENT_IMAGE)"; exit 1; }
  k apply -k lab/buildkit
  k apply -k lab/agent/k8s
  for s in buildkit/buildkit-daemon-certs build-agents/buildkit-client-certs \
           build-agents/azp-register build-agents/azp-keda-read; do
    k -n "${s%%/*}" get secret "${s#*/}" >/dev/null 2>&1 || echo "Still missing: secret $s"
  done
}

status() {
  k get nodes -o wide
  k -n keda get pods
  k -n buildkit get pods,svc
  k -n build-agents get scaledjob,jobs,pods,cronjob
}

delete() {
  read -r -p "Delete the whole $CLUSTER cluster? Type yes: " answer
  [[ "$answer" == "yes" ]] || { echo "Cancelled"; exit 1; }
  kind delete cluster --name "$CLUSTER"
}

case "${1:-}" in
  create|image|apply|status|delete) "$1" ;;
  *) sed -n '2,9p' "$0"; exit 2 ;;
esac
