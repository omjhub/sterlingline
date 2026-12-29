#!/usr/bin/env bash
# Apply exactly the plan that was made, checked and approved earlier in this run.
# Runs inside AzureCLI@2 with the environment's apply identity (main branch only).
#
# Usage: tools/ci/terraform-apply.sh <env> <path to .tfplan>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tools/ci/terraform-env.sh
source "$here/terraform-env.sh" "$1"
plan_file="$2"

# A saved plan carries its own variables. If the state changed since the plan was made,
# Terraform refuses it as stale and nothing is applied.
terraform -chdir="$dir" apply -input=false -no-color "$plan_file"
