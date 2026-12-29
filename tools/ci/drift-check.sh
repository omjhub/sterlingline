#!/usr/bin/env bash
# SR-18: nightly drift check. Plans an environment against the real estate with the
# read-only identity; any difference means something was changed outside Terraform.
# On drift it opens (or updates) one Azure Boards issue and fails the run.
#
# Usage: tools/ci/drift-check.sh <env>   (inside AzureCLI@2)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tools/ci/terraform-env.sh
source "$here/terraform-env.sh" "$1"

drift="$(mktemp)"
set +e
terraform -chdir="$dir" plan -lock=false -detailed-exitcode -no-color > "$drift"
rc=$?
set -e
cat "$drift"

case "$rc" in
  0) echo "No drift in $env_name."; exit 0 ;;
  2) ;;
  *) echo "##vso[task.logissue type=error]Drift check could not plan $env_name"; exit 1 ;;
esac

summary="$(grep -E '^Plan:' "$drift" || echo 'Changes found')"
changed="$(grep -E '^  # ' "$drift" | sed 's/^  # //' | head -20)"
title="Drift detected in $env_name"
run_url="${SYSTEM_COLLECTIONURI}${SYSTEM_TEAMPROJECT}/_build/results?buildId=${BUILD_BUILDID}"
api="${SYSTEM_COLLECTIONURI}${SYSTEM_TEAMPROJECT}/_apis/wit"
auth=(-H "Authorization: Bearer ${SYSTEM_ACCESSTOKEN:?SYSTEM_ACCESSTOKEN not mapped}")

# One open issue per environment: find it before creating a new one.
query="SELECT [System.Id] FROM WorkItems WHERE [System.TeamProject] = @project AND [System.WorkItemType] = 'Issue' AND [System.Title] = '$title' AND [System.State] <> 'Closed'"
existing="$(jq -n --arg q "$query" '{query: $q}' | curl -fsS "${auth[@]}" -H 'Content-Type: application/json' \
  -d @- "$api/wiql?api-version=7.1" | jq -r '.workItems[0].id // empty')"

body_html="<p><b>${summary}</b> in <b>${env_name}</b>, found by the nightly drift check (SR-18).</p><p>Resources affected:</p><pre>$(sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' <<<"$changed")</pre><p>Run: <a href=\"${run_url}\">${run_url}</a></p><p>Next: find who changed it (Activity log), then either bring the change into Terraform through a pull request or let the next apply put it back.</p>"

if [[ -n "$existing" ]]; then
  jq -n --arg c "$body_html" '{text: $c}' | curl -fsS "${auth[@]}" -H 'Content-Type: application/json' \
    -d @- "$api/workItems/$existing/comments?api-version=7.1-preview.4" > /dev/null
  echo "##vso[task.logissue type=error]Drift in $env_name. Comment added to open work item AB#$existing."
else
  id="$(jq -n --arg t "$title" --arg d "$body_html" '[
      {op: "add", path: "/fields/System.Title", value: $t},
      {op: "add", path: "/fields/System.Description", value: $d},
      {op: "add", path: "/fields/System.Tags", value: "drift; SR-18"},
      {op: "add", path: "/fields/Microsoft.VSTS.Common.Priority", value: 1}
    ]' | curl -fsS "${auth[@]}" -H 'Content-Type: application/json-patch+json' \
      -d @- "$api/workitems/\$Issue?api-version=7.1" | jq -r '.id')"
  echo "##vso[task.logissue type=error]Drift in $env_name. Opened work item AB#$id."
fi
exit 1
