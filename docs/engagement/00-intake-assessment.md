# Intake assessment: SterlingLine Payments Platform v1.0.0

| | |
| --- | --- |
| Client | SterlingLine (UK e-money institution) |
| Codebase | `sterlingline` v1.0.0, as handed over |
| Engagement | Secure delivery platform: DevSecOps, platform and resilience |
| Assessed by | Platform security team |
| Status | Baseline, before any remediation |

## Summary

The application works as described: transfers are accepted, fraud-checked and settled correctly, and all 12 existing unit tests pass. It is not ready for a regulated production environment. We found 3 critical, 6 high and 4 medium issues across application security, supply chain, configuration and operations, plus delivery gaps that explain the client's recent incidents. None of the issues blocks the engagement; all are scheduled in the delivery plan.

## How we assessed it

1. Read every file in the repository.
2. Ran both unit test suites: API 5 passed, worker 7 passed.
3. Ran the full transfer flow against PostgreSQL 16 and Redis: completed, blocked (limit), failed (unknown account) and failed (insufficient funds) paths all behave correctly.
4. Audited Python dependencies with `pip-audit`.
5. Reviewed Dockerfiles, Compose, nginx and the release runbook against CIS Docker guidance and OWASP ASVS 5.0 Level 2.

## Findings

Severity uses likelihood and impact for a payments service handling customer funds. IDs match the threat model.

| ID | Severity | Finding | Evidence | Planned fix |
| --- | --- | --- | --- | --- |
| F01 | Critical | No authentication or authorisation. Any caller can move money out of any account | `services/api/app/main.py`, all `/api/v1` routes | OAuth 2.1 client credentials (Keycloak), account ownership checks, idempotency keys |
| F02 | Critical | Stored cross-site scripting in the merchant dashboard. Account IDs are free text and rendered with `innerHTML` | `services/web/index.html` lines 27 and 30; `services/api/app/schemas.py` line 8 | Render with `textContent`, validate account ID format, strict Content-Security-Policy |
| F03 | Critical | 7 known vulnerabilities in Starlette 0.41.3 (PYSEC-2026-161, -248, -249, -1941, -1942, -2280, -2281), pulled in by FastAPI 0.115.6. Fixes need a FastAPI upgrade | `pip-audit` on `services/api/requirements.txt` | Upgrade FastAPI; hashed lockfile; dependency scanning in CI; Renovate |
| F04 | High | Only direct dependencies are pinned; no lockfile or hashes. A hijacked transitive package can enter a build | `services/*/requirements.txt` | `uv lock` with hashes, SBOM per image |
| F05 | High | Containers run as root on full `python:3.12` images, not pinned by digest; nginx runs as root on port 80 | `services/*/Dockerfile`, `services/web/nginx.conf` line 2 | Multi-stage Chainguard images, non-root, read-only filesystem, digest pins |
| F06 | High | Database password committed in Compose and repeated as code defaults | `docker-compose.yml` line 7; `services/*/config.py` | Secrets from OpenBao and Key Vault; remove defaults; rotate |
| F07 | High | Plain HTTP only: no TLS at the edge, no encryption between services | `services/web/nginx.conf`; service URLs | Gateway API with cert-manager, TLS 1.2/1.3, HSTS; Istio ambient mTLS |
| F08 | High | Manual SSH releases with no record of which version is live and no tested rollback | `docs/runbooks/manual-deploy.md` | Azure Pipelines, signed images, GitOps with Argo CD, rollback by `git revert` |
| F09 | High | No CI pipeline, scanning, SBOM or image signing | Repository has no pipeline definition | Azure Pipelines templates with SAST, SCA, secrets, IaC and image scanning, SBOM, SLSA provenance, Cosign |
| F10 | Medium | A transfer can be lost if the worker stops between taking it off the queue and committing | `services/worker/worker/main.py` line 75 (`brpop`) | Redis Streams with acknowledgement; reconciliation of stuck `PENDING` transfers |
| F11 | Medium | `/readyz` returns raw exception text, which can include internal host and role names | `services/api/app/main.py` line 42; worker `health.py` | Generic 503 body; detail to logs only |
| F12 | Medium | No upper bound on `amount_pence`; values beyond BIGINT cause a 500 instead of a 422 | `services/api/app/schemas.py` line 10 | Upper bound in the model; contract tests |
| F13 | Medium | Fraud rule v2 flags any amount divisible by 8, about 12.5% of genuine transfers. Safe only while the flag is off | `services/worker/worker/fraud.py` | Feature flag service, canary release watching block rate, fraud team review of the rule |

## Delivery and platform gaps

| Gap | Impact |
| --- | --- |
| No infrastructure as code; servers and storage created by hand | Explains the public KYC bucket incident; no drift detection |
| No Kubernetes manifests, Helm chart or GitOps configuration | No repeatable environments |
| No metrics, traces or structured audit trail | Slow incident diagnosis; weak evidence for FCA incident reporting |
| No disaster recovery site or tested recovery | Cannot show "make a payment" stays within its impact tolerance |
| No object storage in the codebase although KYC documents exist | Storage controls must be designed from scratch |

## What works well

- Money is stored as integer pence with database checks against negative balances and amounts.
- Settlement runs in a single database transaction with row locks, so concurrent transfers cannot overspend.
- SQL is fully parameterised; no injection found.
- API and worker both expose liveness and readiness endpoints, ready for Kubernetes probes.
- Versioned API (`/api/v1`) with OpenAPI documentation.

## Baseline measurements

| Measure | v1.0.0 value |
| --- | --- |
| Unit tests | 12 passing (API 5, worker 7) |
| Known dependency vulnerabilities | 7 (API, all in Starlette), 0 (worker) |
| Images running as root | 3 of 3 |
| Images pinned by digest | 0 of 3 |
| Signed images | 0 of 3 |
| Traffic encrypted in transit | 0% |
| Deployment method | Manual SSH, about 2 hours |

These figures are the "before" column for the engagement's final report.
