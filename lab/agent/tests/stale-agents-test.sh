#!/usr/bin/env bash
# Tests the reaper's selection (lab/agent/stale-agents.jq) on a recorded-shape answer.
# "Now" is fixed at 2027-01-02T12:00:00Z with the default 15-minute minimum age.
# Expected: 11 and 17 (finished k8s- agents, 2 hours and exactly 15 minutes old).
# Kept: 12 online, 13 has a job, 14 only 5 minutes old, 15 the template, 16 the old VM agent.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

now="$(jq -n '"2027-01-02T12:00:00Z" | fromdateiso8601')"
got="$(jq -r --arg prefix k8s- --argjson now "$now" --argjson min 900 \
  -f "$here/../stale-agents.jq" "$here/agents.json")"
want=$'11 k8s-azp-agent-abcde-1a2b3\n17 k8s-azp-agent-uvwxy-3c4d5'

if [[ "$got" != "$want" ]]; then
  echo "FAIL: reaper would remove:"
  echo "$got"
  echo "expected:"
  echo "$want"
  exit 1
fi
echo "PASS: reaper removes only finished k8s- agents older than 15 minutes"
