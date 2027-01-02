# Changelog

## Unreleased (Phase 2)

- Build agents run as one Kubernetes pod per pipeline job on a one-node kind cluster, scaled by KEDA, with rootless BuildKit for image builds (ADR-0005, R14).
- The Multipass VM agent `sterling-lab-01` and its cloud-init definition are removed.

## 1.1.0 (Phase 1, 2027-01-02)

Security fixes from the Phase 1 code review and threat model. Evidence: `docs/phase-1-exit-check.md`.

- Keycloak sign-in; every `/api/v1` route checks the token and account ownership (F01).
- Dashboard renders data as text, with a strict Content-Security-Policy (F02).
- Input limits, idempotency keys and generic error bodies (F11, F12, CR-09).
- Locked, hashed dependencies; Starlette advisories fixed (F03, F04).
- Non-root, read-only containers pinned by digest (F05).
- Secrets out of the repository; old database password rotated; least-privilege database roles and Redis ACLs (F06, AB#27).
- Redis Streams with acknowledgement, sorted locks, reconciliation and velocity limits (F10, T24, SR-13, AB#20).
- HTTPS-only edge with a SterlingLine CA certificate; port 8000 closed; forged hosts rejected (F07, CR-20).
- Azure estate in Terraform; private KYC storage with a customer-managed key (incident 2).
- Infrastructure pipeline with Checkov, Conftest and slsec gates, approved applies and nightly drift and role checks.

## 1.0.0

- Payments API (`/api/v1`) for accounts and transfers.
- Transfer worker with single-transfer limit and v2 pattern rule (behind `FRAUD_RULE_V2_ENABLED`).
- Worker health endpoints on port 8081.
- Confirmation of Payee check (behind `PAYEE_CHECK_ENABLED`, stub provider).
- Merchant dashboard with GBP formatting.
- PostgreSQL migrations and synthetic development data.
- Payday peak k6 load test.
