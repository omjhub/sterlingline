# Keycloak realm (F01)

`sterlingline-realm.json` is the whole identity design for the lab, reviewed like code.
Keycloak 26.8.4 imports it on first start (`start-dev --import-realm`). If the realm
already exists, the import is skipped, so after editing the file run
`docker compose rm -sf keycloak && docker compose up -d keycloak` to re-import.

## Design

| Client | Type | Flow | Accounts claim |
|---|---|---|---|
| `merchant-ashworth` | Confidential | Client credentials (machine to machine) | `["ACC001"]`, fixed in the client |
| `merchant-pennine` | Confidential | Client credentials | `["ACC002"]` |
| `sterlingline-dashboard` | Public, no secret | Authorization code with PKCE (S256 required) | From the user's `accounts` attribute |

| User | Accounts |
|---|---|
| `ashworth.ops` | ACC001 |
| `pennine.ops` | ACC002 |

- Every token carries `aud: sterlingline-api` (audience mapper) and lives 5 minutes.
- Only an admin can view or edit a user's `accounts` attribute (declarative user
  profile). A user cannot give themselves another merchant's account.
- Implicit flow and password grant are off on every client. The dashboard's redirect
  URI is an exact match, not a wildcard.
- Brute-force protection is on; passwords need 12+ characters.
- Issuer is pinned with `KC_HOSTNAME=http://localhost:8081`, so a token has the same
  `iss` whether it was requested from the Mac or from inside Docker.

## Secrets

The realm file holds placeholders such as `${MERCHANT_ASHWORTH_SECRET}`. Keycloak fills
them from environment variables at import. The values live only in `.env.keycloak`
(git-ignored), which only the Keycloak container reads. Create it once:

```
cat > .env.keycloak <<EOF
KC_BOOTSTRAP_ADMIN_USERNAME=admin
KC_BOOTSTRAP_ADMIN_PASSWORD=$(openssl rand -base64 24)
MERCHANT_ASHWORTH_SECRET=$(openssl rand -hex 32)
MERCHANT_PENNINE_SECRET=$(openssl rand -hex 32)
ASHWORTH_OPS_PASSWORD=$(openssl rand -base64 18)
PENNINE_OPS_PASSWORD=$(openssl rand -base64 18)
EOF
chmod 600 .env.keycloak
```

## Lab only

Development mode uses an in-memory H2 database and plain HTTP on localhost. The Azure
build runs Keycloak in production mode with TLS and PostgreSQL.
