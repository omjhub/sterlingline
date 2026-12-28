#!/usr/bin/env bash
# T24 / SR-12 evidence: two workers settle opposite transfers at the same time with no
# deadlock. Usage: ./scripts/opposite-transfers.sh [transfers per direction, default 100]
set -euo pipefail
cd "$(dirname "$0")/.."
N=${1:-100}
[ -f .env.keycloak ] || { echo "missing .env.keycloak (see lab/keycloak/README.md)"; exit 1; }
set -a; source .env.keycloak; set +a

# F07: everything goes through the HTTPS edge; curl trusts the lab root CA.
export CURL_CA_BUNDLE="$PWD/lab/pki/root_ca.crt"
KC=https://localhost/realms/sterlingline/protocol/openid-connect/token
API=https://localhost/api/v1
token() {
  curl -sf -u "$1:$2" -d grant_type=client_credentials "$KC" \
    | python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])'
}
ASHWORTH=$(token merchant-ashworth "$MERCHANT_ASHWORTH_SECRET")
PENNINE=$(token merchant-pennine "$MERCHANT_PENNINE_SECRET")
sql() { docker compose exec -T postgres psql -U sterlingline -d sterlingline -tAc "$1"; }

fire() {  # token from to
  for _ in $(seq 1 "$N"); do
    curl -s -o /dev/null -w '%{http_code}\n' -X POST "$API/transfers" -H "Authorization: Bearer $1" \
      -H "Idempotency-Key: $(python3 -c 'import uuid; print(uuid.uuid4())')" \
      -H 'Content-Type: application/json' \
      -d "{\"from_account\":\"$2\",\"to_account\":\"$3\",\"amount_pence\":100,\"reference\":\"opposite\"}"
  done
}

echo "1. Two workers"
docker compose up -d --no-deps --scale worker=2 worker >/dev/null 2>&1
sleep 6
# One ISO timestamp for both SQL and docker logs, 5 seconds early to allow for clock drift.
START=$(python3 -c 'import datetime as d; print((d.datetime.now(d.timezone.utc) - d.timedelta(seconds=5)).strftime("%Y-%m-%dT%H:%M:%SZ"))')

echo "2. $N transfers ACC001 -> ACC002 and $N ACC002 -> ACC001, sent at the same time"
OUT_A=$(mktemp); OUT_B=$(mktemp)
fire "$ASHWORTH" ACC001 ACC002 > "$OUT_A" &
fire "$PENNINE" ACC002 ACC001 > "$OUT_B" &
wait
echo "   accepted (202): $(cat "$OUT_A" "$OUT_B" | grep -c '^202$') of $((2 * N))"
rm -f "$OUT_A" "$OUT_B"

echo "3. Waiting for the workers to settle them"
for _ in $(seq 1 60); do
  [ "$(sql "SELECT count(*) FROM transfers WHERE status = 'PENDING' AND created_at >= '$START'")" = "0" ] && break
  sleep 2
done
sql "SELECT status, count(*) FROM transfers WHERE reference = 'opposite' AND created_at >= '$START' GROUP BY status" \
  | sed 's/^/   /'
echo "   settled per worker:"
docker compose logs --since "$START" worker | grep ': COMPLETED' | awk '{print $1}' | sort | uniq -c | sed 's/^/   /'
echo "   deadlocks reported by Postgres or the workers: $(docker compose logs --since "$START" postgres worker | grep -ci deadlock || true)"

echo "4. Reconciliation"
docker compose run --rm --no-deps worker python -m worker.reconcile | sed 's/^/   /'
