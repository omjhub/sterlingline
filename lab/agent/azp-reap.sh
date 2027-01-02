#!/usr/bin/env bash
# Removes the pool registrations of ephemeral agents that have finished. Runs every 10
# minutes as a CronJob (lab/agent/k8s/reaper-cronjob.yaml). It removes only agents named
# with the pods' prefix (k8s-), offline, with no job, older than 15 minutes, so it never
# touches the template agent or anything registered by hand.
set -euo pipefail

: "${AZP_URL:?AZP_URL is not set}"
: "${AZP_POOL:?AZP_POOL is not set}"
: "${AZP_TOKEN_FILE:?AZP_TOKEN_FILE is not set}"
prefix="${AZP_AGENT_PREFIX:-k8s-}"
min_age="${AZP_REAP_MIN_AGE_SECONDS:-900}"
filter="${AZP_STALE_FILTER:-/usr/local/share/azp/stale-agents.jq}"
api="api-version=7.1"

# The token reaches curl through a config file descriptor, never its command line.
azp() {
  curl -fsS --retry 3 --proto '=https' --tlsv1.2 \
    --config <(printf 'user = ":%s"\n' "$(cat "$AZP_TOKEN_FILE")") "$@"
}

pool_query="$(jq -rn --arg p "$AZP_POOL" '$p | @uri')"
pool_id="$(azp "$AZP_URL/_apis/distributedtask/pools?poolName=$pool_query&$api" | jq -r '.value[0].id // empty')"
if [[ -z "$pool_id" ]]; then
  echo "error: pool $AZP_POOL not found" >&2
  exit 1
fi

agents="$(azp "$AZP_URL/_apis/distributedtask/pools/$pool_id/agents?includeAssignedRequest=true&$api")"
# Run the filter on its own line so a jq failure stops the script (set -e). Inside
# `mapfile < <(...)` a failure would be ignored and the run would report "0 removed".
selected="$(jq -r --arg prefix "$prefix" --argjson now "$(date +%s)" \
  --argjson min "$min_age" -f "$filter" <<<"$agents")"
stale=()
if [[ -n "$selected" ]]; then
  mapfile -t stale <<<"$selected"
fi

for entry in "${stale[@]}"; do
  id="${entry%% *}"
  name="${entry#* }"
  azp -X DELETE -o /dev/null "$AZP_URL/_apis/distributedtask/pools/$pool_id/agents/$id?$api"
  echo "removed $name (id $id)"
done

echo "pool $AZP_POOL: $(jq '.value | length' <<<"$agents") agents checked, ${#stale[@]} removed"
