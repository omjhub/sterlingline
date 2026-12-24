# STRIDE threats: SterlingLine v1.0.0

| | |
|---|---|
| Owner | Omajuwa Okotie (OO) |
| Model | `sterlingline.json` (Threat Dragon), diagrams `dfd-level-0.png` and `dfd-level-1.png` |
| Method | STRIDE per element and per flow crossing a trust boundary |
| Status | Reviewed by OO for Phase 0 (AB#2, AB#3); second-engineer review in Step 9 |

## How to read this

Score is likelihood x impact, each 1 to 5. In Threat Dragon, 15 and above is High, 8 to 14 Medium, below 8 Low. Each threat names the control that answers it and the requirement in `../requirements.md` that makes the control testable. Threats are sorted by score.

**Origin**: T01 to T14 come from the plan's threat model starter, confirmed against the Level 1 diagram. T15 to T23 were added in this review, drafted with Claude and checked against the code. T24 to T26 came from STRIDE GPT (Gemini) and were checked against the code. Every row was reviewed by OO.

## Threats in v1.0.0

| ID | Element or flow | STRIDE | Threat | L | I | Score | Control | Requirement | Phase | Source |
|---|---|---|---|---|---|---|---|---|---|---|
| T01 | api (FastAPI) | Spoofing, Elevation of privilege | Anyone can call POST /api/v1/transfers and move money from any account | 5 | 5 | 25 | OAuth 2.1 client credentials (Keycloak), account ownership check on every call | SR-01, SR-09 | 1 | plan; proved in Step 3.1 (Screenshot 09) |
| T07 | Docker host (compose) | Tampering | A hijacked dependency or base image enters the build, because nothing is locked, hashed or pinned by digest | 5 | 5 | 25 | Hashed lockfiles, digest pins, SCA in CI, SBOM, signing, Kyverno verify at deploy | SR-15, SR-17 | 1, 2 | plan; incident 3; F03, F04 |
| T02 | Wallet API calls (Level 0) | Information disclosure | Wallet tokens read by a man-in-the-middle proxy on public Wi-Fi | 4 | 5 | 20 | HTTPS only, HSTS, SPKI pinning with a backup pin | SR-08, SR-14, SR-20 | 3 | plan; incident 4 |
| T03 | Manual SSH release | Tampering, Repudiation | An unreviewed manual SSH release changes production, and nothing records who changed what | 4 | 5 | 20 | Azure Pipelines, GitOps with Argo CD, signed commits, main ruleset | SR-16 | 0, 3 | plan; incident 1; F08 |
| T04 | KYC documents and results (Level 0) | Information disclosure | KYC identity documents exposed in publicly readable storage | 4 | 5 | 20 | Storage defined in Terraform with Checkov and Conftest; private endpoints; daily drift detection | SR-18 | 1 | plan; incident 2 |
| T15 | api (FastAPI) | Information disclosure | GET /api/v1/accounts and GET /api/v1/transfers return every merchant's name, balance and payment history to anyone | 5 | 4 | 20 | Authentication and ownership filtering on every read | SR-01 | 1 | AC-10 |
| T19 | Config (compose, .env, code defaults) | Information disclosure | The database password is in the repository and repeated as code defaults, so anyone with the code can reach the database | 4 | 5 | 20 | Secrets from OpenBao and Key Vault, no defaults in code, rotate the exposed password | SR-07 | 3 | AC-14; F06 |
| T05 | Page and transfer list | Tampering, Information disclosure | Script stored in a transfer field runs in other merchants' browsers and can steal their sessions | 4 | 4 | 16 | Output encoding with textContent, account ID allow list, strict CSP | SR-02, SR-03 | 1 | plan; proved in Step 3.1 (Screenshot 10) |
| T16 | /api/v1 calls (HTTP :8000, no auth) | Tampering | A captured transfer request is replayed and pays out twice, because there is no idempotency key | 4 | 4 | 16 | Idempotency key per transfer, stored and checked server-side | SR-04 | 1 | AC-03 |
| T09 | Insert transfer, read accounts (SQL) | Information disclosure, Tampering | Plain-text traffic between services can be read or changed inside the network | 3 | 5 | 15 | mTLS between services (Istio ambient), TLS to PostgreSQL and Redis | SR-08 | 3 | plan; F07 |
| T13 | web (nginx) | Elevation of privilege | A flaw in a container running as root on a full base image gives an attacker root on the host | 3 | 5 | 15 | Non-root, read-only filesystem, no capabilities, minimal images, Falco detections | SR-23 (new) | 2 | plan; F05 |
| T20 | PostgreSQL (accounts, transfers) | Tampering, Repudiation | Anyone with the database password can change balances directly as the database superuser (the app logs in as the bootstrap user), and no audit trail records it | 3 | 5 | 15 | Separate least-privilege DB roles for api and worker, database audit logging, balance reconciliation | SR-06, SR-07 | 3, 4 | analyst review; superuser detail from STRIDE GPT |
| T08 | worker | Denial of service | A bad fraud rule (v2 flags every amount divisible by 8) blocks about 12.5% of genuine payments when switched on | 3 | 4 | 12 | Feature flags, canary release watching the block rate, automatic rollback | SR-24 (new) | 5 | plan; incident 5; F13 |
| T10 | /api/v1 calls (HTTP :8000, no auth) | Denial of service | A transfer flood or salary-day spike exhausts the API, and the unbounded Redis queue grows until it runs out of memory | 4 | 3 | 12 | Rate limits at the gateway, autoscaling, queue length limit and back-pressure | SR-11 | 3, 4 | plan; loadtest/salary-day.js; Redis memory point from STRIDE GPT |
| T11 | Pop transfer ID | Repudiation, Denial of service | A transfer is lost if the worker stops after BRPOP removes it and before it commits, with no record it existed in the queue | 3 | 4 | 12 | Redis Streams with acknowledgement, reconciliation of stuck PENDING transfers, audit log | SR-13, SR-06 | 1 | plan; F10 |
| T18 | Redis (transfer queue) | Tampering, Spoofing | Redis has no authentication, so anything on the network can add, remove or reorder queued transfers | 3 | 4 | 12 | Redis AUTH with per-service ACLs, network policy so only api and worker can reach it, TLS | SR-07, SR-08 | 3 | analyst review of docker-compose.yml |
| T22 | Dashboard and transfer form (HTTP :8080) | Information disclosure, Tampering | The dashboard is served over plain HTTP on the public internet, so traffic can be read and the page changed in transit | 3 | 4 | 12 | TLS 1.2+ at the gateway with cert-manager; HSTS | SR-08, SR-14 | 3 | F07 |
| T23 | API client (merchant system or anyone) | Repudiation | A merchant can deny sending a transfer, because no request is tied to an authenticated client identity | 3 | 4 | 12 | Client credentials per merchant; security event log with client ID | SR-06, SR-09 | 1, 4 | analyst review |
| T26 | api (FastAPI) | Denial of service, Elevation of privilege | An attacker uses a published Starlette 0.41.3 advisory against the public API; impact depends on the advisory (check f03-pip-audit.md), made worse because the container runs as root | 3 | 4 | 12 | Upgrade FastAPI and Starlette; dependency scanning in CI; non-root containers | SR-15, SR-23 | 1 | STRIDE GPT (Gemini); its remote-code-execution claim reduced to what the advisories show |
| T12 | api (FastAPI) | Information disclosure | /readyz returns raw exception text, revealing internal hostnames and database role names | 3 | 3 | 9 | Generic 503 body; detail to logs only | SR-05 | 1 | plan; F11 |
| T21 | web (nginx) | Information disclosure | No security headers (HSTS, nosniff, Cache-Control: no-store), so pages can be downgraded, mis-sniffed or cached with merchant data | 3 | 3 | 9 | Set the headers in nginx; ZAP baseline scan in CI | SR-14 | 1 | analyst review of nginx.conf |
| T17 | api (FastAPI) | Denial of service | An amount larger than BIGINT causes a 500 error instead of a 4xx, and shows how the service fails | 4 | 2 | 8 | Upper bound in the request model; contract tests | SR-03, SR-05 | 1 | AC-11; F12 |
| T24 | worker | Denial of service, Repudiation | Once more than one worker runs, two opposite transfers (A to B, B to A) lock the accounts in different orders and deadlock; PostgreSQL aborts one, and because BRPOP already removed it, that transfer is lost | 2 | 4 | 8 | Lock accounts in a fixed order (sorted IDs); Redis Streams with acknowledgement so an aborted transfer is retried | SR-12, SR-13 | 1 | STRIDE GPT (Gemini); not possible in v1.0.0, which runs one worker |
| T25 | api (FastAPI) | Denial of service | Account and reference fields have no length limit (TEXT columns, free-text model), so huge strings fill the database and slow every dashboard that renders them every 3 seconds | 3 | 2 | 6 | Length limits and the ACC-number allow list in the request model | SR-03 | 1 | STRIDE GPT (Gemini) |

## Threats to the delivery platform (not in v1.0.0)

These apply once the platform built in this engagement exists. They stay in the model so they are not forgotten.

| ID | Element | STRIDE | Threat | L | I | Score | Control | Requirement | Phase | Source |
|---|---|---|---|---|---|---|---|---|---|---|
| T06 | Delivery platform (CI agent) | Elevation of privilege | CI agent credentials are used to deploy anything | 4 | 4 | 16 | Workload identity, no PATs in pipelines, least-privilege service connections, ephemeral agents | SR-07, SR-16 | 1, 2 | plan; applies once CI exists (Step 2 onwards), not to v1.0.0 |
| T14 | Image signing key | Spoofing | The image signing key is stolen and used to sign a malicious image | 3 | 5 | 15 | Key in Azure Key Vault, used only through the agent's identity; rotation runbook | SR-17 | 2 | plan; applies once signing exists (Phase 2) |

## Out of scope, with reasons

- **Sponsor bank and wallet back end**: not in the v1.0.0 codebase. Settlement and wallet flows are threat-modelled when they are built.
- **SQL injection**: every query uses parameters (psycopg `%s` placeholders).
- **Double spend through concurrency**: the worker locks rows (`SELECT ... FOR UPDATE`) in one transaction. Kept as a regression test under SR-12.
- **Direct access to PostgreSQL and Redis from outside the host**: their ports are not published in `docker-compose.yml`; only 8000 (api) and 8080 (web) are. T18 and T20 assume an attacker already on the host or the Docker network.

## Gaps found during this review

Two threats had no requirement, so two were added to `../requirements.md`:

- **SR-23** for T13 and T26 (root containers, F05).
- **SR-24** for T08 (unsafe release of fraud rules, F13).

## AI review record

Two different AI sources were used, so neither marks its own work.

| Source | Proposed | Already covered | Added | Changed | Rejected |
|---|---|---|---|---|---|
| Claude (drafting from code, README and diagrams) | 23 threats, 7 privacy threats | n/a | 23 + 7 kept after review | 0 | 0 |
| STRIDE GPT 0.21 with Gemini 3.8 Flash (`stride-gpt-report.md`) | 21 | 16 | 2 (T24, T25) | 2 (T10 enriched; T26 impact reduced) | 1 |

**What STRIDE GPT added**: the deadlock once workers scale (T24), unbounded text fields (T25), Redis running out of memory under a flood (added to T10), and the fact that the app uses the database superuser (added to T20).

**What it changed**: it claimed the Starlette advisories give remote code execution. The advisories in `../../evidence/phase-0/f03-pip-audit.md` decide the real impact, so T26 is scored on them, not on the claim.

**What was rejected**: it said the sponsor bank settlement integration is unauthenticated and unencrypted, and quoted that as if it came from the system description. The description never says this, and the integration is not in v1.0.0. That is a hallucination, and the reason every AI line is checked against the code.

**Its MITRE ATT&CK mappings** are kept in `stride-gpt-report.md` for reference but not copied here; several are loose fits (for example T1070 Indicator Removal for repudiation).
