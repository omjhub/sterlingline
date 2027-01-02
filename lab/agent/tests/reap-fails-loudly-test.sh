#!/usr/bin/env bash
# The reaper must fail, not report "0 removed", when its filter cannot be read.
# Runs azp-reap.sh against a stand-in curl that answers from the recorded fixture.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/curl" <<STUB
#!/usr/bin/env bash
case "\${!#}" in
  *poolName=*) echo '{"value":[{"id":42}]}' ;;
  *agents\?*) cat "$here/agents.json" ;;
esac
STUB
chmod +x "$tmp/curl"
echo "dummy" > "$tmp/token"

run() {
  PATH="$tmp:$PATH" AZP_URL=https://dev.azure.com/example AZP_POOL=sterlingline-lab \
    AZP_TOKEN_FILE="$tmp/token" AZP_STALE_FILTER="$1" bash "$here/../azp-reap.sh"
}

if run "$tmp/missing.jq" >/dev/null 2>&1; then
  echo "FAIL: reaper exited 0 with an unreadable filter"
  exit 1
fi
out="$(run "$here/../stale-agents.jq")"
grep -q "7 agents checked" <<<"$out" || { echo "FAIL: normal run did not finish: $out"; exit 1; }
echo "PASS: reaper fails when its filter is unreadable and completes when it is readable"
