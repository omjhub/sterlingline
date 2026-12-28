#!/usr/bin/env bash
# F10 evidence: a worker killed in the middle of a transfer loses nothing and pays once.
# 1. One worker is restarted with a 20-second pause inside its settlement transaction.
# 2. A transfer is sent; the worker moves the money, then pauses before committing.
# 3. The worker is killed (SIGKILL). Postgres rolls the transaction back; the message
#    stays unacknowledged in the Redis stream.
# 4. A normal worker starts, reclaims the message after 60 seconds and completes it.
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

balance() { docker compose exec -T postgres psql -U sterlingline -d sterlingline -tAc \
  "SELECT balance_pence FROM accounts WHERE id = 'ACC001'"; }
status_of() { curl -s -H "Authorization: Bearer $TOKEN" "$API/transfers/$1" \
  | python3 -c 'import sys, json; print(json.load(sys.stdin)["status"])'; }
unacked() { docker compose exec -T redis sh -c 'redis-cli --no-auth-warning --user worker \
  --pass "$(cat /run/secrets/redis_worker_password)" xpending transfers.stream transfer-workers' | head -1; }

echo "1. One worker, with a 20-second pause before it commits"
CHAOS_PAUSE_BEFORE_COMMIT_S=20 docker compose up -d --no-deps --scale worker=1 worker >/dev/null 2>&1
sleep 6
BEFORE=$(balance)

echo "2. Send GBP 12.34 from ACC001 to ACC002"
TID=$(curl -s -X POST "$API/transfers" -H "Authorization: Bearer $TOKEN" \
  -H "Idempotency-Key: $(python3 -c 'import uuid; print(uuid.uuid4())')" -H 'Content-Type: application/json' \
  -d '{"from_account":"ACC001","to_account":"ACC002","amount_pence":1234,"reference":"crash test"}' \
  | python3 -c 'import sys, json; print(json.load(sys.stdin)["id"])')
echo "   transfer $TID"
sleep 5

echo "3. Kill the worker (SIGKILL) while it is inside the transaction"
docker compose kill -s SIGKILL worker >/dev/null 2>&1
echo "   status: $(status_of "$TID") | ACC001 balance: $BEFORE -> $(balance) | unacknowledged: $(unacked)"

echo "4. Start a normal worker; it reclaims the message once it has been idle for 60 seconds"
CHAOS_PAUSE_BEFORE_COMMIT_S=0 docker compose up -d --no-deps worker >/dev/null 2>&1
for _ in $(seq 1 24); do
  [ "$(status_of "$TID")" = "COMPLETED" ] && break
  sleep 5
done
AFTER=$(balance)
echo "   status: $(status_of "$TID") | ACC001 balance: $BEFORE -> $AFTER (taken: $((BEFORE - AFTER)) pence, expected 1234)"
docker compose logs worker | grep -E "reclaimed transfer $TID|transfer $TID:" | sed 's/^/   /' || true
