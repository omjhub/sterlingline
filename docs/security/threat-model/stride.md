# STRIDE threats: SterlingLine v1.0.0

| | |
|---|---|
| Owner | Omajuwa Okotie (OO) |
| Model | `sterlingline.json` (Threat Dragon), diagrams `dfd-level-0.png` and `dfd-level-1.png` |
| Method | STRIDE per element and per flow crossing a trust boundary |
| Status | Baseline for v1.0.0, kept unchanged. Reviewed by OO and by a hostile AI review (Gemini) for Phase 0; human review outstanding (R07, `../phase-0-review.md`). Rescored after Phase 1 in `phase-1-rereview.md` |

## How to read this

Score is likelihood x impact, each 1 to 5. In Threat Dragon, 15 and above is High, 8 to 14 Medium, below 8 Low. Each threat names the control that answers it and the requirement in `../requirements.md` that makes the control testable. Threats are sorted by score.

**Scope**: v1.0.0 as it runs today (Level 1), plus Level 0 flows from the client brief (T02, T04) that SterlingLine is already responsible for. Threats to things not built yet are in the second table.

**Origin**: T01 to T14 come from the plan's threat model starter, confirmed against the Level 1 diagram. T15 to T23 were drafted with Claude and checked against the code. T24 to T26 came from STRIDE GPT (Gemini). T27 to T33 and several rescorings came from the Phase 0 hostile review (Gemini). Every row was reviewed by OO.

## Threats in v1.0.0

| ID | Element or flow | STRIDE | Threat | L | I | Score | Control | Requirement | Phase | Source |
|---|---|---|---|---|---|---|---|---|---|---|
| T01 | api (FastAPI) | Spoofing, Elevation of privilege | Anyone can call POST /api/v1/transfers and move money from any account | 5 | 5 | 25 | OAuth 2.1 client credentials (Keycloak), account ownership check on every call | SR-01, SR-09 | 1 | plan; proved in Step 3.1 (Screenshot 09) |
| T07 | Packages and base images | Tampering | A hijacked dependency or base image enters the build, because nothing is locked, hashed or pinned by digest | 5 | 5 | 25 | Hashed lockfiles, digest pins, SCA in CI, SBOM, signing, Kyverno verify at deploy | SR-15, SR-17 | 1, 2 | plan; incident 3; F03, F04 |
| T02 | Wallet API calls (Level 0) | Information disclosure | Wallet tokens read by a man-in-the-middle proxy on public Wi-Fi | 4 | 5 | 20 | HTTPS only, HSTS, SPKI pinning with a backup pin | SR-08, SR-14, SR-20 | 3 | plan; incident 4 |
| T03 | Manual SSH release | Tampering, Repudiation | An unreviewed manual SSH release changes production, and nothing records who changed what | 4 | 5 | 20 | Azure Pipelines, GitOps with Argo CD, signed commits, main ruleset | SR-16 | 0, 3 | plan; incident 1; F08 |
| T04 | KYC documents and results (Level 0) | Information disclosure | KYC identity documents exposed in publicly readable storage | 4 | 5 | 20 | Private-by-default storage with customer-managed keys, created only through Terraform with Checkov and Conftest gates; daily drift detection | SR-18, SR-28 | 1 | plan; incident 2 |
| T15 | api (FastAPI) | Information disclosure | GET /api/v1/accounts and GET /api/v1/transfers return every merchant's name, balance and payment history to anyone | 5 | 4 | 20 | Authentication and ownership filtering on every read | SR-01 | 1 | AC-10 |
| T16 | /api/v1 calls (HTTP :8000, no auth) | Tampering | A captured transfer request is replayed and pays out twice, because there is no idempotency key | 4 | 5 | 20 | Idempotency key per transfer, stored and checked server-side | SR-04 | 1 | AC-03; impact raised in Phase 0 review |
| T19 | Config (compose, .env, code defaults) | Information disclosure | The database password is in the repository and repeated as code defaults; anyone who reaches the Docker network (through code execution in api, a host compromise, or a later exposed port) can use it | 4 | 5 | 20 | Remove secrets and defaults from code, rotate the exposed password, secrets manager | SR-07 | 1, 3 | AC-14; F06; precondition stated in Phase 0 review |
| T05 | Page and transfer list | Tampering, Information disclosure | Script stored in a transfer field runs in other merchants' browsers, so an attacker can act as them in the dashboard (and steal their sessions once sign-in exists) | 4 | 4 | 16 | Output encoding with textContent, account ID allow list, strict CSP | SR-02, SR-03 | 1 | plan; proved in Step 3.1 (Screenshot 10) |
| T27 | worker | Tampering | A fraudster splits a large payment into many transfers just under the single-transfer limit, and the fraud check never sees the total | 4 | 4 | 16 | Velocity rules on count and amount per merchant over rolling windows | SR-27 | 1 | AC-12; added in Phase 0 review |
| T08 | worker | Denial of service | A bad fraud rule (v2 flags every amount divisible by 8) blocks about 12.5% of genuine payments when switched on, breaching the impact tolerance for making a payment | 3 | 5 | 15 | Feature flags, canary release with a block-rate threshold, automatic rollback | SR-24 | 5 | plan; incident 5; F13; impact raised in Phase 0 review |
| T09 | Insert transfer, read accounts (SQL) | Information disclosure, Tampering | Plain-text traffic between services can be read or changed inside the network | 3 | 5 | 15 | mTLS between services (Istio ambient), TLS to PostgreSQL and Redis | SR-08 | 3 | plan; F07 |
| T13 | web (nginx) | Elevation of privilege | web, api and worker run as root on full base images with default capabilities, so any code execution in a container has full control inside it and a container escape to the host is easier and more damaging | 3 | 5 | 15 | Non-root, read-only filesystem, no capabilities, minimal images, Falco detections | SR-23 | 1 | plan; F05; reworded and widened in Phase 0 review |
| T20 | PostgreSQL (accounts, transfers) | Tampering, Repudiation | Anyone with the database password can change balances directly as the database superuser (the app logs in as the bootstrap user), and no audit trail records it | 3 | 5 | 15 | Separate least-privilege DB roles for api and worker, database audit logging, daily balance reconciliation | SR-31, SR-06, SR-13 | 1, 4 | analyst review; superuser detail from STRIDE GPT |
| T22 | Dashboard and transfer form (HTTP :8080) | Information disclosure, Tampering | The dashboard is served over plain HTTP on the public internet, so an attacker on the network path can read traffic and inject script that bypasses every browser-side control | 3 | 5 | 15 | TLS 1.2+ at the edge before any credentials or personal data are handled; HSTS | SR-08, SR-14 | 1 | F07; impact raised in Phase 0 review |
| T29 | PostgreSQL (accounts, transfers) | Denial of service, Tampering | The ledger is lost or corrupted (failure, mistake or ransomware) with no backups at all, only a Docker volume, so balances and transfers cannot be restored | 3 | 5 | 15 | Synchronous replica (RPO 0), immutable backups kept separately, tested restores, reconciliation before reopening | SR-19 | 4 | added in Phase 0 review |
| T10 | /api/v1 calls (HTTP :8000, no auth) | Denial of service | A transfer flood or salary-day spike exhausts the API, and the unbounded Redis queue grows until it runs out of memory | 4 | 3 | 12 | Rate limits at the gateway, autoscaling, queue length limit and back-pressure | SR-11 | 3, 4 | plan; loadtest/salary-day.js; Redis memory point from STRIDE GPT |
| T11 | Pop transfer ID | Repudiation, Denial of service | A transfer is lost if the worker stops after BRPOP removes it and before it commits, with no record it existed in the queue | 3 | 4 | 12 | Redis Streams with acknowledgement, reconciliation of stuck PENDING transfers, audit log | SR-13, SR-06 | 1 | plan; F10 |
| T18 | Redis (transfer queue) | Tampering, Spoofing | Redis has no authentication, so anything on the Docker network (for example code running in a compromised api container) can add, remove or reorder queued transfers | 3 | 4 | 12 | Redis AUTH with per-service ACLs, network rules so only api and worker can reach it, TLS | SR-31, SR-08 | 1, 3 | analyst review of docker-compose.yml |
| T23 | API client (merchant system or anyone) | Repudiation | A merchant can deny sending a transfer, because no request is tied to an authenticated client identity | 3 | 4 | 12 | Client credentials per merchant; security event log with client ID | SR-06, SR-09 | 1, 4 | analyst review |
| T25 | api (FastAPI) | Denial of service | Account and reference fields have no length limit, so huge strings stored once slow or crash the dashboard for every merchant, because it re-renders the shared transfer list every 3 seconds | 3 | 4 | 12 | Length limits and the account ID allow list in the request model | SR-03 | 1 | STRIDE GPT (Gemini); impact raised in Phase 0 review |
| T26 | api (FastAPI) | Denial of service, Elevation of privilege | An attacker uses a published Starlette 0.41.3 advisory against the public API; impact depends on the advisory (check f03-pip-audit.md), made worse because the container runs as root | 3 | 4 | 12 | Upgrade FastAPI and Starlette; dependency scanning in CI; non-root containers | SR-15, SR-23 | 1 | STRIDE GPT (Gemini); its remote-code-execution claim reduced to what the advisories show |
| T24 | worker | Denial of service, Repudiation | Once more than one worker runs, two opposite transfers (A to B, B to A) lock the accounts in different orders and deadlock; PostgreSQL aborts one, and because BRPOP already removed it, that transfer is lost. Release blocker: fix before a second worker runs | 2 | 5 | 10 | Lock accounts in a fixed order (sorted IDs); acknowledged queue so an aborted transfer is retried | SR-12, SR-13 | 1 | STRIDE GPT (Gemini); impact raised in Phase 0 review |
| T12 | api (FastAPI) | Information disclosure | /readyz returns raw exception text, revealing internal hostnames and database role names | 3 | 3 | 9 | Generic 503 body; detail to logs only | SR-05 | 1 | plan; F11 |
| T21 | web (nginx) | Information disclosure | No security headers (HSTS, nosniff, Cache-Control: no-store), so pages can be downgraded, mis-sniffed or cached with merchant data | 3 | 3 | 9 | Set the headers in nginx; ZAP baseline scan in CI | SR-14 | 1 | analyst review of nginx.conf |
| T17 | api (FastAPI) | Denial of service | An amount larger than BIGINT causes a 500 error instead of a 4xx, and shows how the service fails | 4 | 2 | 8 | Upper bound in the request model; contract tests | SR-03, SR-05 | 1 | AC-11; F12 |
| T28 | Proxied /api/v1 calls | Spoofing | Once rate limits and sign-in exist, a client spoofs forwarded headers (X-Forwarded-For, Host) through nginx to dodge limits, and cookie-based dashboard sessions are open to cross-site request forgery | 2 | 3 | 6 | Limits keyed on the token subject, nginx overwrites forwarded headers, SameSite cookies and CSRF tokens for the dashboard | SR-11, SR-09 | 1, 3 | added in Phase 0 review |

## Threats to things not built yet

These apply once the delivery platform, KYC upload and the AI copilot exist. They stay in the model so they are not forgotten, and move into the main table when built.

| ID | Element | STRIDE | Threat | L | I | Score | Control | Requirement | Phase | Source |
|---|---|---|---|---|---|---|---|---|---|---|
| T06 | Delivery platform (CI agent) | Elevation of privilege | CI agent credentials are used to deploy anything | 4 | 4 | 16 | Workload identity, no PATs in pipelines, least-privilege service connections, ephemeral agents | SR-07, SR-16 | 1, 2 | plan; applies once CI exists (Step 2 onwards), not to v1.0.0 |
| T14 | Image signing key | Spoofing | The image signing key is stolen and used to sign a malicious image | 3 | 5 | 15 | Key in Azure Key Vault, used only through the agent's identity; rotation runbook | SR-17 | 2 | plan; applies once signing exists (Phase 2) |
| T30 | AI copilot (Phase 5) | Elevation of privilege | Text hidden in a runbook or log tricks the copilot into a harmful action (indirect prompt injection) | 3 | 5 | 15 | Read-only tools by default, human approval for changes, least-privilege identity | SR-30 | 5 | AC-09; added in Phase 0 review |
| T31 | KYC upload (Phase 1) | Tampering, Denial of service | A malicious or oversized file is uploaded as a KYC document and harms the system or the people who open it | 3 | 4 | 12 | File type and size checks, malware scanning, storage outside the web root; ASVS V5 in scope from Phase 1 | SR-28, SR-03 | 1 | added in Phase 0 review |
| T32 | Self-hosted build agent | Elevation of privilege | The build agent runs as a user with passwordless sudo, so a malicious build step gains root on the lab VM | 2 | 4 | 8 | Dedicated non-sudo agent user; agent rebuilt from cloud-init if in doubt | SR-16 | 1 | Phase 0 guide 8.5; risk R14 |
| T33 | Issuing CA key | Spoofing | The issuing CA key stored on the laptop until Phase 3 is stolen and used to mint trusted certificates for any internal service | 2 | 5 | 10 | Key encrypted, kept outside the repo, moved to OpenBao in Phase 3 before staging or production rely on it | SR-08 | 3 | ADR-0002; risk R15 |

## Out of scope, with reasons

- **Sponsor bank settlement and wallet back end**: not in the v1.0.0 codebase. Threat-modelled when they are built.
- **SQL injection**: every query uses parameters (psycopg `%s` placeholders).
- **Double spend through concurrency with one worker**: the worker locks rows (`SELECT ... FOR UPDATE`) in one transaction. The multi-worker case is T24.

## Network exposure

Only ports 8000 (api) and 8080 (web) are published to the host; PostgreSQL and Redis are not. That does **not** make them safe: they share one Docker network with api, which is internet-facing, runs as root and has known advisories (T13, T26). Code execution in api reaches Redis with no password (T18) and PostgreSQL as superuser with the password from the code (T19, T20). The "Data tier" box on the diagram is a logical grouping, not a network boundary, until Phase 3 network policies.

## Gaps found during review

- STRIDE review: SR-23 (root containers) and SR-24 (unsafe fraud rule release).
- Phase 0 hostile review: SR-27 (fraud velocity), SR-28 (private storage), SR-29 (AI transparency), SR-30 (copilot least privilege), SR-31 (database and Redis least privilege). See `../phase-0-review.md`.

## AI review record

Different AI sources were used for drafting and for checking, so no source checks its own output.

| Source | Role | Proposed | Already covered | Added | Changed | Rejected |
|---|---|---|---|---|---|---|
| Claude | Drafted T15 to T23 and checked T01 to T14 from the plan starter; drafted P01 to P07 | 9 new threats, 7 privacy threats | n/a | 9 + 7 | 0 | 0 |
| STRIDE GPT 0.21, Gemini 3.8 Flash (`stride-gpt-report.md`) | Independent threat list | 21 | 16 | 2 (T24, T25) | 2 (T10, T26) | 1 |
| Gemini, hostile reviewer (`../phase-0-review-gemini.md`) | Review of all Phase 0 documents | 38 points | see `../phase-0-review.md` | | | |

P08 and P09 came from the DPIA, not from an AI tool.

**STRIDE GPT** added the multi-worker deadlock (T24), unbounded text fields (T25), Redis memory exhaustion (T10) and the database superuser (T20). It claimed remote code execution from the Starlette advisories; T26 is scored on what `../../evidence/phase-0/f03-pip-audit.md` shows instead. It also invented a quote saying the sponsor bank integration is unauthenticated; that line was rejected as a hallucination.
