#!/usr/bin/env bash
# F01 smoke test against the running Compose stack. Prints status codes only;
# tokens and secrets are never printed.
#   401: no token     403: Ashworth's token on Pennine's account     202: owner's transfer
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env.keycloak ] || { echo "missing .env.keycloak (see lab/keycloak/README.md)"; exit 1; }
set -a; source .env.keycloak; set +a

# F07: everything goes through the HTTPS edge; curl trusts the lab root CA.
export CURL_CA_BUNDLE="$PWD/lab/pki/root_ca.crt"
KC=https://localhost/realms/sterlingline/protocol/openid-connect/token
API=https://localhost/api/v1

token() {  # client_id secret
  curl -sf -u "$1:$2" -d grant_type=client_credentials "$KC" \
    | python3 -c 'import sys, json; print(json.load(sys.stdin)["access_token"])'
}

ASHWORTH=$(token merchant-ashworth "$MERCHANT_ASHWORTH_SECRET")
PENNINE=$(token merchant-pennine "$MERCHANT_PENNINE_SECRET")
newkey() { python3 -c "import uuid; print(uuid.uuid4())"; }
PENNINE_TO_ASHWORTH='{"from_account":"ACC002","to_account":"ACC001","amount_pence":500,"reference":"smoke test"}'

status() {  # label, then curl arguments. Each call is a new payment, so a new Idempotency-Key.
  local label=$1; shift
  printf '%-44s %s\n' "$label" \
    "$(curl -s -o /dev/null -w '%{http_code}' -H "Idempotency-Key: $(newkey)" "$@")"
}

echo "F01 authentication and authorisation"
status "No token                          (want 401)" -X POST "$API/transfers" \
  -H 'Content-Type: application/json' -d "$PENNINE_TO_ASHWORTH"
status "Ashworth spends Pennine's ACC002  (want 403)" -X POST "$API/transfers" \
  -H "Authorization: Bearer $ASHWORTH" -H 'Content-Type: application/json' -d "$PENNINE_TO_ASHWORTH"
status "Pennine spends its own ACC002     (want 202)" -X POST "$API/transfers" \
  -H "Authorization: Bearer $PENNINE" -H 'Content-Type: application/json' -d "$PENNINE_TO_ASHWORTH"
status "Tampered token                    (want 401)" "$API/accounts" \
  -H "Authorization: Bearer ${PENNINE%????}AAAA"

echo
echo "CR-09 idempotency: the same key sent twice creates one transfer"
KEY=$(newkey)
for attempt in first replay; do
  curl -s -o /dev/null -D - -X POST "$API/transfers" -H "Authorization: Bearer $PENNINE" \
    -H "Idempotency-Key: $KEY" -H 'Content-Type: application/json' -d "$PENNINE_TO_ASHWORTH" \
    | awk -v a="$attempt" 'NR==1{code=$2} tolower($1)=="idempotent-replayed:"{r=$2} END{printf "%-44s %s %s\n", a" request", code, (r?"(replayed, not paid again)":"")}'
done

echo
echo "Accounts Ashworth can see (want ACC001 only):"
curl -s -H "Authorization: Bearer $ASHWORTH" "$API/accounts"; echo
