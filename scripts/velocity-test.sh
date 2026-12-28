#!/usr/bin/env bash
# AB#20 evidence: GBP 250,000 split into 11 transfers of GBP 24,000 within an hour.
# The first 10 (GBP 240,000) complete; the 11th would take the hour to GBP 264,000
# and is blocked by the velocity rule. Run it once per hour: earlier runs count too.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env.keycloak ] || { echo "missing .env.keycloak (see lab/keycloak/README.md)"; exit 1; }
set -a; source .env.keycloak; set +a

# F07: everything goes through the HTTPS edge; curl trusts the lab root CA.
export CURL_CA_BUNDLE="$PWD/lab/pki/root_ca.crt"
KC=https://localhost/realms/sterlingline/protocol/openid-connect/token
API=https://localhost/api/v1
TOKEN=$(curl -sf -u "merchant-ashworth:$MERCHANT_ASHWORTH_SECRET" -d grant_type=client_credentials "$KC" \
  | python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])')

for n in $(seq 1 11); do
  TID=$(curl -s -X POST "$API/transfers" -H "Authorization: Bearer $TOKEN" \
    -H "Idempotency-Key: $(python3 -c 'import uuid; print(uuid.uuid4())')" -H 'Content-Type: application/json' \
    -d '{"from_account":"ACC001","to_account":"ACC003","amount_pence":2400000,"reference":"velocity test"}' \
    | python3 -c 'import sys, json; print(json.load(sys.stdin)["id"])')
  for _ in $(seq 1 30); do   # wait for the worker, so each transfer sees the ones before it
    RESULT=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/transfers/$TID")
    grep -q '"PENDING"' <<< "$RESULT" || break
    sleep 1
  done
  echo "$RESULT" | python3 -c "import sys, json; r = json.load(sys.stdin); \
print(f'transfer {$n:>2} of 11, GBP 24,000: {r[\"status\"]:<9} {r[\"reason\"] or \"\"}')"
done
