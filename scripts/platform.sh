#!/usr/bin/env bash
# Run Terraform for the platform stack with credentials taken from the macOS
# Keychain and the Azure CLI session, so no secret is typed on the command line,
# stored in a file or kept in shell history.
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
# Assigned, then exported: `export X="$(...)"` would hide a missing Keychain item.
AZDO_PERSONAL_ACCESS_TOKEN="$(secret sterlingline-azdo-pat)"
export AZDO_PERSONAL_ACCESS_TOKEN
# HCP Terraform API token, used to read and write state. Kept in the Keychain
# instead of the plain-text file that `terraform login` would create.
TF_TOKEN_app_terraform_io="$(secret sterlingline-hcp-token)"
export TF_TOKEN_app_terraform_io

# Azure (Step 8, pipeline identities): the Azure CLI session. The subscription is chosen
# by NAME and must be Enabled, the same rule as scripts/infra.sh.
SUBSCRIPTION_NAME="${SUBSCRIPTION_NAME:-Subscription 1}"
az account show >/dev/null 2>&1 || { echo "Not signed in to Azure. Run: az login" >&2; exit 1; }
sub_id=$(az account list --only-show-errors --query "[?name=='$SUBSCRIPTION_NAME' && state=='Enabled'].id | [0]" -o tsv)
[ -n "$sub_id" ] || { echo "No Enabled subscription named '$SUBSCRIPTION_NAME'." >&2; exit 1; }
export ARM_SUBSCRIPTION_ID="$sub_id" TF_VAR_subscription_id="$sub_id"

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
