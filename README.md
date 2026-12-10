# SterlingLine Payments Platform

SterlingLine lets UK merchants send pound sterling transfers. Merchants submit a transfer through the API or the merchant dashboard; a background worker runs fraud checks and moves the money between accounts.

## Architecture

```
browser ──> web (nginx :8080) ──/api/v1──> api (FastAPI :8000) ──> PostgreSQL
                                                │
                                                └── Redis queue ──> worker ──> PostgreSQL
```

| Service | Purpose | Port |
| --- | --- | --- |
| `web` | Merchant dashboard (static site served by nginx, proxies `/api/`) | 8080 |
| `api` | REST API for accounts and transfers | 8000 |
| `worker` | Consumes queued transfers, applies fraud rules, settles balances | 8081 (health only) |
| `postgres` | Accounts and transfers | 5432 (internal) |
| `redis` | Transfer queue | 6379 (internal) |

All amounts are stored and exchanged in pence (100 pence = 1 GBP).

## Getting started

Requirements: Docker Engine with Compose v2 (or Docker Desktop).

```bash
cp .env.example .env
make up            # or: docker compose up --build -d
```

- Dashboard: http://localhost:8080
- API docs (OpenAPI): http://localhost:8000/docs

Send a test transfer:

```bash
curl -X POST localhost:8000/api/v1/transfers \
  -H 'Content-Type: application/json' \
  -d '{"from_account":"ACC001","to_account":"ACC002","amount_pence":150000,"reference":"INV-1042"}'

curl localhost:8000/api/v1/transfers
```

Stop the stack with `make down`, or `make reset` to also delete local data.

## Running the tests

```bash
cd services/api
python -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q
```

The worker has its own suite in `services/worker` (same steps). `make test` runs both.

## API

| Method | Path | Description |
| --- | --- | --- |
| GET | `/healthz` | Liveness |
| GET | `/readyz` | Readiness (checks PostgreSQL and Redis) |
| GET | `/api/v1/accounts` | Accounts and balances in pence |
| POST | `/api/v1/transfers` | Queue a transfer; returns `202 Accepted` |
| GET | `/api/v1/transfers` | 20 most recent transfers |
| GET | `/api/v1/transfers/{id}` | Transfer status: `PENDING`, `COMPLETED`, `FAILED` or `BLOCKED` |

The worker exposes `GET /healthz` and `GET /readyz` on port 8081.

## Configuration

| Variable | Default | Description |
| --- | --- | --- |
| `DATABASE_URL` | see `.env.example` | PostgreSQL connection string |
| `REDIS_URL` | `redis://redis:6379/0` | Redis connection string |
| `TRANSFER_QUEUE` | `transfers` | Redis list used as the transfer queue |
| `PAYEE_CHECK_ENABLED` | `false` | Runs a Confirmation of Payee check before accepting a transfer |
| `FRAUD_RULE_V2_ENABLED` | `false` | Turns on the v2 amount-pattern fraud rule (pending fraud team sign-off) |
| `LOG_LEVEL` | `INFO` | Python log level |

## Repository layout

```
db/migrations/      SQL schema and development seed data
docs/runbooks/      Operational runbooks
loadtest/           k6 load tests (payday peak)
services/api/       FastAPI service and tests
services/web/       Merchant dashboard and nginx config
services/worker/    Transfer worker, fraud rules and tests
```

## Operations

Production runs in SterlingLine's data centre. Releases are currently deployed by the on-call engineer; see [docs/runbooks/manual-deploy.md](docs/runbooks/manual-deploy.md).

The payday load test (`loadtest/payday-peak.js`) needs [k6](https://k6.io): `k6 run loadtest/payday-peak.js`.

---

SterlingLine is a fictional company. All names, accounts and data in this repository are synthetic.
