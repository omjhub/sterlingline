#!/usr/bin/env bash
# F07: issue (or renew) the 90-day edge certificate from the SterlingLine Issuing CA.
# It asks for the Issuing CA key password (in your password manager). Run it again
# before the certificate expires, then: docker compose up -d --force-recreate web
set -euo pipefail
cd "$(dirname "$0")/.."
PKI="$HOME/sterlingline-pki"
CA_KEY="$PKI/intermediate_ca.key"
[ -f "$CA_KEY" ] || { echo "missing $CA_KEY. Files in $PKI:"; ls -la "$PKI"; exit 1; }
chmod 700 "$PKI"   # only you can open the folder on this Mac

step certificate create localhost "$PKI/server.crt" "$PKI/server.key" \
  --profile leaf \
  --ca lab/pki/intermediate_ca.crt --ca-key "$CA_KEY" \
  --san localhost --san sterlingline.local --san 127.0.0.1 \
  --not-after 2160h \
  --no-password --insecure \
  --bundle --force

# nginx runs as an unprivileged user inside the container and must read both files; the
# folder above stays private to you.
chmod 644 "$PKI/server.crt" "$PKI/server.key"

step certificate verify "$PKI/server.crt" --roots lab/pki/root_ca.crt
step certificate inspect "$PKI/server.crt" --short
echo "Chain verified up to the SterlingLine Root CA."
