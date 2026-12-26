# Security requirements: SterlingLine Payments Platform

| | |
|---|---|
| Owner | Omajuwa Okotie (OO), DevSecOps lead |
| System | SterlingLine v1.0.0 (API, worker, merchant dashboard) and its delivery platform |
| Standard | OWASP ASVS 5.0.0 (May 2025), Level 2, plus the sponsor bank's platform requirements |
| Status | Draft for Phase 0 review (work item AB#3) |

## How to read this

Each requirement is a rule the system must meet, written so it can be tested. It names:

- **Source**: the ASVS 5.0.0 requirement ID (written `v5.0.0-<chapter>.<section>.<number>`) or the sponsor bank requirement it comes from.
- **Addresses**: the intake finding (F01 to F13), incident, threat (T) or privacy threat (P) it answers. T and P IDs are assigned in the threat model (Step 5).
- **Verified by**: the test or evidence that proves it is met. A requirement with no way to verify it is not a requirement.
- **Phase**: when it is implemented and proved.

Level 2 is the ASVS level for applications that handle sensitive data such as payments. Two Level 3 requirements are adopted on purpose and marked **(L3)**: service-to-service mTLS, because the sponsor bank requires it, and atomic state checks, because a race in a payment flow moves real money.

## Application requirements

| ID | Requirement | Source (ASVS 5.0.0) | Addresses | Verified by | Phase |
|---|---|---|---|---|---|
| SR-01 | Every API call that reads or moves money is authenticated, and the caller may only act on accounts it owns. Authorisation is enforced in the API, never in the dashboard | v5.0.0-8.2.1, v5.0.0-8.2.2, v5.0.0-8.3.1 | F01, T01, T15, T23, AC-01, AC-02, AC-10, P01 | `slsec authz-test`, pentest | 1 |
| SR-02 | All untrusted data shown in the dashboard is encoded for the context it lands in: HTML text through `textContent` (never `innerHTML`), URLs through an allow list of schemes, and no untrusted data in script or style. A strict Content-Security-Policy is set | v5.0.0-1.2.1, v5.0.0-1.2.3, v5.0.0-3.4.3 | F02, T05, AC-04 | Unit test, OWASP ZAP | 1 |
| SR-03 | Every input is validated on the server against an allow list: account IDs match the account ID format (opaque, non-sequential, see P06); amounts are whole pence from 1 to 25,000,000 (the single-transfer limit in the fraud service); `reference` is at most 140 characters of printable text; every string has a maximum length. Invalid input returns 4xx, never 5xx | v5.0.0-2.2.1, v5.0.0-2.2.2, v5.0.0-2.3.2 | F02, F12, T17, T25, AC-11, P06 | Contract tests | 1 |
| SR-04 | Each transfer request carries an idempotency key; a replayed or retried request never moves money twice | v5.0.0-2.3.3 | T01, T16, AC-03 | Unit test, pentest | 1 |
| SR-05 | Error responses never expose internal details (stack traces, hostnames, queries, role names), and failure reasons shown to a caller reveal nothing about accounts the caller does not own; the detail goes to logs only | v5.0.0-16.5.1 | F11, T12, AC-13, P05 | Unit test | 1 |
| SR-06 | Security events (sign-in, failed authorisation, transfer, block, policy change, database role use) are logged with who, what, when and where, without PII, and shipped to a separate system | v5.0.0-16.2.1, v5.0.0-16.2.5, v5.0.0-16.3.2, v5.0.0-16.3.3, v5.0.0-16.4.3 | T11, T20, T23, P01, DR-03 | Log review, Sentinel rules | 1 (no PII in logs), 4 (central logging) |
| SR-07 | No secrets in code, images or config files, and no secret defaults in code; backend secrets live in a secrets manager, are short-lived, and each service can read only its own. The database password exposed in v1.0.0 is rotated | v5.0.0-13.3.1, v5.0.0-13.3.2 | F06, T19, AC-14 | Gitleaks, secrets manager audit log | 1 (remove from code, rotate), 3 (OpenBao) |
| SR-08 | All traffic uses TLS 1.2 or 1.3. External traffic (users, merchants, the KYC provider) is encrypted before any real personal data or credentials are handled; service-to-service traffic uses mTLS with certificates from the internal CA | v5.0.0-12.1.1, v5.0.0-12.3.1, v5.0.0-12.3.4, v5.0.0-12.3.5 (L3), sponsor bank req. 3 | F07, T09, T22, AC-05, DR-07 | testssl.sh, mesh report | 1 (external TLS), 3 (internal mTLS) |
| SR-09 | Machine-to-machine API clients use OAuth 2.1 client credentials; the browser dashboard signs in through Keycloak with the authorization code flow and PKCE, never a client secret in the browser. The API accepts only access tokens issued for it (audience), enforces their scopes, and each client gets only the scopes it needs | v5.0.0-10.3.1, v5.0.0-10.3.2, v5.0.0-10.4.11 | F01, T01, T23 | Token tests, Keycloak client review | 1 |
| SR-10 | Request bodies accept only the documented fields; unknown fields such as `status` are rejected, so a caller cannot set values the server owns | v5.0.0-15.3.3 | T01, AC-16 | Contract tests | 1 |
| SR-11 | Every API route, including reads and health checks, is rate-limited per client and globally. Starting limits: 10 transfer requests per client per second (burst 20) and 600 per minute; 50 read requests per client per second; global limits set from the salary-day load test. Limits and the client identity they use (token subject, never a forwarded IP header from the internet) are documented | v5.0.0-2.4.1 | T10, T28, AC-08 | Load test, gateway config | 3 |
| SR-12 | The balance check and the debit happen in one database transaction with row locks, taken in a fixed order (sorted account IDs) so concurrent workers cannot deadlock or overspend. Must be in place before more than one worker runs | v5.0.0-2.3.3, v5.0.0-15.4.2 (L3) | T24, AC-17 | Concurrency test with several workers | 1 |
| SR-13 | A failure during processing never completes a transfer, and a transfer taken off the queue is never lost (acknowledged queue); stuck or orphaned transfers and account balances are reconciled automatically every day | v5.0.0-16.5.3 | F10, T11, T20, T24, AC-17 | Chaos test on the worker, reconciliation report | 1 |
| SR-14 | Responses set HSTS, `X-Content-Type-Options: nosniff` and `Cache-Control: no-store` for data that is not public | v5.0.0-3.4.1, v5.0.0-3.4.4, v5.0.0-14.3.2 | F07, T21, T22 | ZAP baseline scan | 1 |
| SR-15 | Vulnerable components, in Python dependencies and in container image layers (OS packages, nginx, PostgreSQL, Redis), are fixed within set time frames by CVSS v4 base severity: critical 7 days, high 30 days, and within 48 hours for anything on the CISA Known Exploited Vulnerabilities list. If no fix exists in time, a compensating control is recorded and the risk is accepted by its owner | v5.0.0-15.1.1, v5.0.0-15.2.1 | F03, F04, T07, T26, AC-06, AC-15 | pip-audit and Trivy in CI, Renovate, exceptions log | 1 |

## Platform requirements (sponsor bank)

ASVS covers the application. These come from the sponsor bank's list and cover how the system is built, released and run.

| ID | Requirement | Source | Addresses | Verified by | Phase |
|---|---|---|---|---|---|
| SR-16 | Every production change is reviewed by a second person, signed and traceable to a commit, a work item and a person | Sponsor bank req. 1 | F08, T03, AC-07 | `main` ruleset, Argo CD history | 0, 3 |
| SR-17 | Every production image has an SBOM and signed SLSA provenance, verified before it can run | Sponsor bank req. 2 | F04, F09, T07 | `cosign verify-attestation`, Kyverno | 2, 3 |
| SR-18 | No infrastructure exists outside reviewed code; drift is detected daily | Sponsor bank req. 5 | Incident 2, T04 | Drift report | 1 |
| SR-19 | "Make a payment" stays within its impact tolerance of 2 hours: its end-to-end dependencies (people, processes, technology, the sponsor bank and other third parties) are mapped and tested against severe but plausible scenarios. Committed transfers are never lost on recovery (RPO 0 through a synchronous replica); backups are immutable and kept separately; balances are reconciled before payment traffic reopens | Sponsor bank req. 6, FCA SYSC 15A | Incident 1, T29 | DR drill, scenario test report, reconciliation | 4 |
| SR-20 | The mobile wallet pins the API's public key, with a backup pin | Sponsor bank req. 4 | Incident 4, T02 | mitmproxy test | 3 |
| SR-21 | No customer PII leaves the platform in an LLM prompt: the LLM gateway redacts or blocks it before any request leaves, and automated tests prove it with seeded PII; traces are reviewed as a second check | UK GDPR, client AI policy | P02, DR-04 | Gateway redaction tests, Langfuse trace review | 2 |
| SR-22 | Deployed images contain no source control metadata (`.git`) or build-only tools | v5.0.0-13.4.1 | F05 | Image scan, Dockerfile review | 2 |
| SR-23 | Containers run as a non-root user on minimal images pinned by digest, with a read-only filesystem and no added Linux capabilities | CIS Docker Benchmark, sponsor bank req. 2 (ASVS does not cover container hardening) | F05, T13, T26 | Kyverno policy, Trivy config scan | 1 |
| SR-24 | Risky changes such as new fraud rules ship behind a feature flag and a canary. If the canary's block rate exceeds the 7-day baseline by more than 2 percentage points over 10 minutes, the change rolls back automatically within 5 minutes | Sponsor bank req. 1 | F13, T08 | Canary analysis report, flag audit log | 5 |
| SR-25 | KYC personal data, in object storage, in PostgreSQL and at the KYC provider, is deleted automatically five years after the business relationship ends (or after an occasional transaction completes), unless another law or court proceedings require it to be kept. The timer starts from the offboarding event, not the file's age, and each deletion is logged and confirmed by the provider | Money Laundering Regulations 2017 reg. 40, UK GDPR storage limitation | P03, DR-05, DR-08 | Deletion test, deletion log, provider confirmation | 1 |
| SR-26 | KYC documents and KYC check results are reachable only by the compliance role and the onboarding service, enforced by identity and network rules; there is no export path to analytics; every access is logged, unusual volumes alert, and access is reviewed quarterly. The KYC provider works under a processing agreement | v5.0.0-8.2.2, Money Laundering Regulations 2017 reg. 41, UK GDPR Art. 28 | P08, P09, DR-02, DR-06, DR-08 | Access review, audit log, alert test, signed agreement | 1 |
| SR-27 | The fraud service limits each merchant's cumulative transfers by count and amount over rolling windows (for example 1 hour and 24 hours), so splitting a payment below the single-transfer limit is caught | Sponsor bank fraud controls | T27, AC-12 | Fraud rule tests | 1 |
| SR-28 | Object storage for personal data is private by default: public access blocked at account level, encrypted with a customer-managed key in Key Vault, and a policy-as-code gate in the pull request fails any change that weakens this | Sponsor bank req. 5, UK GDPR security | Incident 2, T04, DR-01 | Checkov and Conftest in CI, Azure Policy | 1 |
| SR-29 | Customers are told when AI is used in fraud decisions, and a person reviews every transfer the AI flags before it is blocked for good | UK GDPR transparency and automated decisions | P04 | Notice review, review queue audit | 5 |
| SR-30 | The AI copilot's tools are read-only by default; any action that changes something needs approval from a person, and the copilot runs with its own least-privilege identity | Client AI policy, OWASP Top 10 for LLM Applications | AC-09, T30 | Tool permission tests, approval log | 5 |
| SR-31 | The api and worker use separate least-privilege database roles (no superuser), Redis requires authentication with per-service ACLs, and network rules allow only the services that need each data store to reach it | Least privilege, sponsor bank req. 3 | T18, T20, AC-14 | Role and ACL review, network policy test | 1 (DB roles, Redis auth), 3 (network policy) |

## Out of scope for v1.0.0

These ASVS chapters do not apply yet, and the reason is recorded so a reviewer can challenge it:

- **V5 File handling**: there is no upload in v1.0.0. KYC document upload arrives in Phase 1 and V5 is added then; the DPIA (`dpia-kyc.md`) already sets its privacy requirements (SR-25, SR-26).
- **V6 Authentication** and **V7 Session management**: v1.0.0 has no sign-in at all. Dashboard sign-in through Keycloak arrives in Phase 1 (SR-09), and V6 and V7 come into scope then.
- **V17 WebRTC**: not used.

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-24 | First draft from ASVS 5.0.0 Level 2 and the sponsor bank list | OO |
| 2026-12-24 | Added SR-23 and SR-24 for gaps found in the STRIDE review (T13, T08) | OO |
| 2026-12-24 | Added SR-25 and SR-26 from the KYC DPIA | OO |
| 2026-12-26 | Phase 0 hostile review (see `phase-0-review.md`): made SR-03, SR-11, SR-15, SR-19, SR-24, SR-25 and SR-26 testable; moved external TLS, secret removal and non-root containers into Phase 1; added SR-27 to SR-31; completed the Addresses column | OO |
