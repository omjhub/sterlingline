#!/usr/bin/env bash
# Run Terraform for an infra/ stack, with no secret typed, stored in a file or kept in
# shell history. Mirrors scripts/platform.sh.
#
# Usage: scripts/infra.sh <stack> <init | plan | apply | validate | output | any terraform command>
#   stack: bootstrap | dev | staging | prod | dr
#
# - Azure: the Azure CLI session (az login). The subscription is chosen by NAME and must
#   be Enabled, so Terraform can never act on another subscription by accident.
# - HCP Terraform (bootstrap state only): API token from Keychain item sterlingline-hcp-token.
# - The state storage and Key Vault firewalls allow this Mac's current public IP. If your
#   IP changes, plan and apply bootstrap, then dev.
set -euo pipefail
cd "$(dirname "$0")/.."

usage="usage: scripts/infra.sh <bootstrap|dev|staging|prod|dr> <terraform command>"
stack="${1:?$usage}"
shift
cmd="${1:-plan}"
shift || true

case "$stack" in
  bootstrap)             dir=infra/bootstrap ;;
  dev|staging|prod|dr)   dir="infra/envs/$stack" ;;
  *) echo "$usage" >&2; exit 1 ;;
esac

SUBSCRIPTION_NAME="${SUBSCRIPTION_NAME:-Subscription 1}"
az account show >/dev/null 2>&1 || { echo "Not signed in to Azure. Run: az login" >&2; exit 1; }
sub_id=$(az account list --only-show-errors --query "[?name=='$SUBSCRIPTION_NAME' && state=='Enabled'].id | [0]" -o tsv)
[ -n "$sub_id" ] || { echo "No Enabled subscription named '$SUBSCRIPTION_NAME'." >&2; exit 1; }
export ARM_SUBSCRIPTION_ID="$sub_id" TF_VAR_subscription_id="$sub_id"

# This Mac's public IPv4: allow-listed on the state storage and Key Vault firewalls.
my_ip=$(curl -fsS --max-time 10 https://api.ipify.org)
[[ "$my_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || { echo "Could not read this Mac's public IPv4." >&2; exit 1; }
export TF_VAR_allowed_ips="[\"$my_ip\"]"

if [ "$stack" = bootstrap ]; then
  export TF_TOKEN_app_terraform_io
  TF_TOKEN_app_terraform_io=$(security find-generic-password -a "$USER" -s sterlingline-hcp-token -w 2>/dev/null) || {
    echo "Missing Keychain item 'sterlingline-hcp-token' (see scripts/platform.sh)." >&2; exit 1; }
fi

cd "$dir"
case "$cmd" in
  plan)
    terraform plan -out=stack.tfplan "$@"
    ;;
  apply)
    # Apply exactly the plan that was reviewed, then delete it (it can hold read values).
    terraform apply stack.tfplan "$@"
    rm -f stack.tfplan
    ;;
  *)
    exec terraform "$cmd" "$@"
    ;;
esac
