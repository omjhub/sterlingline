SterlingLine v1.0.0 is a UK payments platform for small merchants (fictional client engagement). It moves money between merchant accounts held with a sponsor bank.

Components (all on one Docker host, docker compose):
- web: nginx serving a single-page merchant dashboard (index.html) on port 8080 over plain HTTP. It proxies /api/ to the api container. The dashboard renders the recent transfers list with innerHTML every 3 seconds. nginx runs as root and sets no security headers.
- api: Python FastAPI service, port 8000, also published directly to the host. Routes: GET /healthz, GET /readyz, GET /api/v1/accounts (all accounts with owner names and balances), POST /api/v1/transfers (from_account, to_account, amount_pence; returns 202 and queues the transfer), GET /api/v1/transfers (last 20 transfers for all merchants), GET /api/v1/transfers/{id}. There is no authentication or authorisation on any route. Account IDs are free text in the request model. No upper bound on amount_pence. /readyz returns raw exception text.
- worker: Python service. Pops transfer IDs from a Redis list with BRPOP, runs a fraud check (single-transfer limit; an optional rule v2 flags amounts divisible by 8), then in one PostgreSQL transaction locks the transfer and both accounts (SELECT ... FOR UPDATE), checks the balance, debits, credits and sets the status to COMPLETED, BLOCKED or FAILED (reason "unknown account" or "insufficient funds").
- PostgreSQL 16: accounts (id like ACC001, owner name, balance in pence) and transfers. Password auth; the password is committed in docker-compose.yml and repeated as code defaults. No TLS.
- Redis 7: transfer queue, no password, no TLS.

Delivery today: engineers release by SSH to the server (git pull, docker compose up). No CI pipeline, scanning, SBOM or image signing. Python dependencies pinned only at the direct level; containers run as root on full python:3.12 images; FastAPI 0.115.6 pulls in Starlette 0.41.3 with known advisories.

Around it (from the client brief, not in this codebase yet): a mobile wallet app, the sponsor bank (settlement), a KYC provider (identity documents). Past incidents: an unreviewed manual deploy broke production; KYC files were found in publicly readable storage; a dependency compromise scare; wallet tokens intercepted on a proxy; a fraud rule release blocked genuine payments.

Users and trust: merchants (browser and their own systems calling the API), wallet customers, SterlingLine engineers. Trust boundaries: internet to the host; host to the data tier (same host today, no network separation).

Data: merchant names, balances, transfer history; KYC documents (personal data) in the wider system. Regulated by the FCA; UK GDPR applies.
