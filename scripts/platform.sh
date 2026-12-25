#!/usr/bin/env bash
# Run Terraform for the platform stack with credentials taken from the macOS
# Keychain, so no secret is typed on the command line, stored in a file or
# kept in shell history.
#
# Usage: scripts/platform.sh init | plan | apply | validate | output | <any terraform command>
#
# One-time Keychain setup (each command prompts for the value):
#   security add-generic-password -a "$USER" -s sterlingline-azdo-pat -w
#   security add-generic-password -a "$USER" -s sterlingline-hcp-token -w
set -euo pipefail

cd "$(dirname "$0")/../platform"

secret() {
  security find-generic-password -a "$USER" -s "$1" -w 2>/dev/null || {
    echo "Missing Keychain item '$1'. See the setup lines at the top of this script." >&2
    exit 1
  }
}

gh auth status >/dev/null 2>&1 || { echo "Not signed in to the GitHub CLI. Run: gh auth login" >&2; exit 1; }

export AZDO_ORG_SERVICE_URL="https://dev.azure.com/sterlingline-eng"
export AZDO_PERSONAL_ACCESS_TOKEN="$(secret sterlingline-azdo-pat)"
# HCP Terraform API token, used to read and write state. Kept in the Keychain
# instead of the plain-text file that `terraform login` would create.
export TF_TOKEN_app_terraform_io="$(secret sterlingline-hcp-token)"

cmd="${1:-plan}"
shift || true

case "$cmd" in
  plan)
    terraform plan -out=platform.tfplan "$@"
    ;;
  apply)
    # Apply exactly the plan that was reviewed, then delete the plan file
    # (it can contain values read from the providers).
    terraform apply -parallelism=1 platform.tfplan "$@"
    rm -f platform.tfplan
    ;;
  *)
    exec terraform "$cmd" "$@"
    ;;
esac
