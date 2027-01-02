#!/usr/bin/env bash
# Plan one environment with its read-only identity, then check the plan against the
# SterlingLine policies with Conftest and slsec. Runs inside AzureCLI@2.
#
# Usage: tools/ci/terraform-plan.sh <dev|staging|prod|dr>
# Output variable: hasChanges (true/false), read by the apply stage.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tools/ci/terraform-env.sh
source "$here/terraform-env.sh" "$1"

out="${BUILD_ARTIFACTSTAGINGDIRECTORY:-$PWD/.ci}/$env_name"
mkdir -p "$out"

# -lock=false: a plan changes nothing, so pull requests never wait on or block each
# other, and the plan identity needs read access to the state only.
set +e
terraform -chdir="$dir" plan -lock=false -detailed-exitcode -no-color -out="$out/$env_name.tfplan" | tee "$out/plan.txt"
rc=${PIPESTATUS[0]}
set -e
case "$rc" in
  0) changes=false ;;
  2) changes=true ;;
  *) echo "##vso[task.logissue type=error]terraform plan failed for $env_name"; exit 1 ;;
esac
echo "##vso[task.setvariable variable=hasChanges;isOutput=true]$changes"

terraform -chdir="$dir" show -json "$out/$env_name.tfplan" > "$out/plan.json"

# Plan summary on the run's Extensions tab.
{
  echo "## $env_name plan"
  echo
  grep -E '^(Plan:|No changes\.)' "$out/plan.txt" || true
  echo
  echo '```'
  sed -n '/Terraform will perform the following actions/,$p' "$out/plan.txt" | head -400
  echo '```'
} > "$out/summary.md"
echo "##vso[task.uploadsummary]$out/summary.md"

# Policy gate. Each failure is raised as a pipeline error, which GitHub shows on the check.
set +e
conftest test --all-namespaces --policy policy/terraform --no-color "$out/plan.json" | tee "$out/conftest.txt"
policy_rc=${PIPESTATUS[0]}
set -e
conftest test --all-namespaces --policy policy/terraform --no-color -o junit "$out/plan.json" > "$out/conftest-junit.xml" || true
if [[ "$policy_rc" -ne 0 ]]; then
  grep '^FAIL' "$out/conftest.txt" | while IFS= read -r line; do
    echo "##vso[task.logissue type=error]$env_name: $(sed -E 's/^FAIL - [^ ]+ - [^ ]+ - //' <<<"$line")"
  done
fi

# SterlingLine's own rules (tools/slsec), a second engine written in Python, on the same plan.
set +e
SLSEC_SRC="$here/../slsec/src" slsec iac-check "$out/plan.json" --junit "$out/slsec-junit.xml" | tee "$out/slsec.txt"
slsec_rc=${PIPESTATUS[0]}
set -e
if [[ "$slsec_rc" -ne 0 ]]; then
  grep -E '^SLS-[0-9]+' "$out/slsec.txt" | while IFS= read -r line; do
    echo "##vso[task.logissue type=error]$env_name: $line"
  done
fi

if [[ "$policy_rc" -ne 0 || "$slsec_rc" -ne 0 ]]; then
  exit 1
fi
echo "Conftest and slsec: every SterlingLine rule passed for $env_name."
