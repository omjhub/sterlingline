#!/usr/bin/env bash
# Issues (or renews) BuildKit's mutual TLS certificates from the SterlingLine Issuing CA and
# loads them into the lab cluster as secrets (ADR-0005):
#   buildkit/buildkit-daemon-certs       server certificate for buildkitd
#   build-agents/buildkit-client-certs   client certificate for agent pods
# Both are 90-day certificates. It asks for the Issuing CA key password twice (once per
# certificate). The new keys go straight into the cluster; the copies on this Mac are
# deleted, so the cluster holds the only ones. Run again before they expire.
set -euo pipefail
cd "$(dirname "$0")/.."

CONTEXT="kind-sterlingline"
PKI="$HOME/sterlingline-pki"
CA_KEY="$PKI/intermediate_ca.key"
OUT="$PKI/buildkit"
k() { kubectl --context "$CONTEXT" "$@"; }

[ -f "$CA_KEY" ] || { echo "missing $CA_KEY. Files in $PKI:"; ls -la "$PKI"; exit 1; }
k get namespace buildkit build-agents >/dev/null \
  || { echo "Create the namespaces first: kubectl apply -k lab/buildkit && kubectl apply -k lab/agent/k8s"; exit 1; }

mkdir -p "$OUT"
chmod 700 "$PKI" "$OUT"

issue() {  # issue NAME FILE_STEM SAN...
  local name="$1" stem="$2"; shift 2
  local sans=()
  for san in "$@"; do sans+=(--san "$san"); done
  echo "Issuing $name (enter the Issuing CA key password)"
  step certificate create "$name" "$OUT/$stem.crt" "$OUT/$stem.key" \
    --profile leaf \
    --ca lab/pki/intermediate_ca.crt --ca-key "$CA_KEY" \
    "${sans[@]}" \
    --not-after 2160h \
    --no-password --insecure \
    --bundle --force
  step certificate verify "$OUT/$stem.crt" --roots lab/pki/root_ca.crt
}

# The name agents connect to, in every form the cluster's DNS accepts.
issue buildkitd server \
  buildkitd buildkitd.buildkit buildkitd.buildkit.svc buildkitd.buildkit.svc.cluster.local
issue build-agent client build-agent

# Each side trusts the SterlingLine root CA; both certificates carry the intermediate.
apply_secret() {  # apply_secret NAMESPACE SECRET STEM
  k -n "$1" create secret generic "$2" \
    --from-file=ca.pem=lab/pki/root_ca.crt \
    --from-file=cert.pem="$OUT/$3.crt" \
    --from-file=key.pem="$OUT/$3.key" \
    --dry-run=client -o yaml | k apply -f -
}
apply_secret buildkit buildkit-daemon-certs server
apply_secret build-agents buildkit-client-certs client

rm -f "$OUT/server.key" "$OUT/client.key"

# A running daemon reads its certificate at start: restart it to use the new one.
if k -n buildkit get deployment buildkitd >/dev/null 2>&1; then
  k -n buildkit rollout restart deployment/buildkitd
  k -n buildkit rollout status deployment/buildkitd --timeout=120s
fi

step certificate inspect "$OUT/server.crt" --short
step certificate inspect "$OUT/client.crt" --short
echo "BuildKit certificates loaded into $CONTEXT; private keys removed from this Mac."
