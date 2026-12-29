#!/usr/bin/env bash
# Sourced by the plan, apply and drift scripts. Sets up Terraform for one environment
# inside an AzureCLI@2 step that is signed in with that environment's service connection.
#
# Sign-in is workload identity federation: Azure DevOps issues a short-lived token for the
# service connection, Entra ID trusts it because of the federated credential on the
# managed identity, and no secret exists anywhere. The ARM_* variables come from the
# pipeline (variable group sterlingline-infra, written by platform/).
set -euo pipefail

env_name="$1"
case "$env_name" in
  dev|staging|prod|dr) ;;
  *) echo "Unknown environment: $env_name" >&2; exit 1 ;;
esac
dir="infra/envs/$env_name"

for v in ARM_USE_OIDC ARM_CLIENT_ID ARM_TENANT_ID ARM_SUBSCRIPTION_ID \
         ARM_ADO_PIPELINE_SERVICE_CONNECTION_ID ARM_OIDC_REQUEST_TOKEN ARM_OIDC_REQUEST_URL; do
  if [[ -z "${!v:-}" || "${!v}" == \$\(* ]]; then
    echo "##vso[task.logissue type=error]$v is not set. Check the variable group sterlingline-infra (platform/)."
    exit 1
  fi
done

export TF_IN_AUTOMATION=true TF_INPUT=false
export TF_VAR_subscription_id="$ARM_SUBSCRIPTION_ID"

# The Key Vault and state firewalls allow named addresses only; the agent shares the lab's
# public IP, which is on the list (scripts/infra.sh sets the same value from the Mac).
my_ip="$(curl -fsS --max-time 10 https://api.ipify.org)"
[[ "$my_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || { echo "Could not read the agent's public IPv4." >&2; exit 1; }
export TF_VAR_allowed_ips="[\"$my_ip\"]"

# -lockfile=readonly: providers must match the committed lock file exactly, hashes included.
terraform -chdir="$dir" init -input=false -lockfile=readonly -no-color
