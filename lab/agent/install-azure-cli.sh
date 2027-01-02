#!/usr/bin/env bash
# Installs the Azure CLI from Microsoft's signed apt repository. The pipelines need it:
# AzureCLI@2 is the task that loads a workload identity service connection (sign-in
# without a secret). Run as root. Used by the agent image (lab/agent/Dockerfile) and, until
# it is removed, by the VM's cloud-init.yaml.
#
# Existing VM:
#   multipass transfer lab/agent/install-azure-cli.sh sterling-lab:/tmp/
#   multipass exec sterling-lab -- sudo bash /tmp/install-azure-cli.sh
set -euo pipefail

# Microsoft (Release signing) key. The download is refused unless it is this key.
MS_KEY_FPR="BC528686B50D79E339D3721CEB3E94ADBE1229CF" # gitleaks:allow public key fingerprint, not a secret

apt-get update -q
apt-get install -y -q apt-transport-https ca-certificates curl gnupg lsb-release

tmp="$(mktemp -d)"
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc -o "$tmp/microsoft.asc"
fpr="$(gpg --show-keys --with-colons "$tmp/microsoft.asc" | awk -F: '/^fpr:/ {print $10; exit}')"
if [[ "$fpr" != "$MS_KEY_FPR" ]]; then
  echo "Unexpected Microsoft signing key fingerprint: $fpr" >&2
  exit 1
fi
install -d -m 0755 /etc/apt/keyrings
gpg --dearmor < "$tmp/microsoft.asc" > /etc/apt/keyrings/microsoft.gpg
chmod 0644 /etc/apt/keyrings/microsoft.gpg
rm -rf "$tmp"

cat > /etc/apt/sources.list.d/azure-cli.sources <<SOURCES
Types: deb
URIs: https://packages.microsoft.com/repos/azure-cli/
Suites: $(lsb_release -cs)
Components: main
Architectures: $(dpkg --print-architecture)
Signed-by: /etc/apt/keyrings/microsoft.gpg
SOURCES

apt-get update -q
apt-get install -y -q azure-cli
az version --output table
