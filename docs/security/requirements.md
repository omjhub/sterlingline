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
| SR-01 | Every API call that reads or moves money is authenticated, and the caller may only act on accounts it owns. Authorisation is enforced in the API, never in the dashboard | v5.0.0-8.2.1, v5.0.0-8.2.2, v5.0.0-8.3.1 | F01, T01 | `slsec authz-test`, pentest | 1 |
| SR-02 | All untrusted data shown in the dashboard is output-encoded for its context (`textContent`, never `innerHTML`), and a strict Content-Security-Policy is set | v5.0.0-1.2.1, v5.0.0-1.2.3, v5.0.0-3.4.3 | F02, T05 | Unit test, OWASP ZAP | 1 |
| SR-03 | Every input is validated on the server against an allow list: account IDs match `ACC` plus digits, amounts are positive with a documented upper bound. Invalid input returns 4xx, never 5xx | v5.0.0-2.2.1, v5.0.0-2.2.2, v5.0.0-2.3.2 | F02, F12 | Contract tests | 1 |
| SR-04 | Each transfer request carries an idempotency key; a replayed or retried request never moves money twice | v5.0.0-2.3.3 | T01 | Unit test, pentest | 1 |
| SR-05 | Error responses never expose internal details (stack traces, hostnames, queries, role names); the detail goes to logs only | v5.0.0-16.5.1 | F11, T12 | Unit test | 1 |
| SR-06 | Security events (sign-in, failed authorisation, transfer, block, policy change) are logged with who, what, when and where, without PII, and shipped to a separate system | v5.0.0-16.2.1, v5.0.0-16.2.5, v5.0.0-16.3.2, v5.0.0-16.3.3, v5.0.0-16.4.3 | T11, P01 | Log review, Sentinel rules | 4 |
| SR-07 | No secrets in code, images or config files; backend secrets live in a secrets manager, are short-lived, and each service can read only its own | v5.0.0-13.3.1, v5.0.0-13.3.2 | F06 | Gitleaks, OpenBao audit log | 3 |
| SR-08 | All traffic uses TLS 1.2 or 1.3; service-to-service traffic uses mTLS with certificates from the internal CA | v5.0.0-12.1.1, v5.0.0-12.3.1, v5.0.0-12.3.4, v5.0.0-12.3.5 (L3), sponsor bank req. 3 | F07, T09 | testssl.sh, mesh report | 3 |
| SR-09 | The API accepts only access tokens issued for it (audience), enforces the scopes in the token, and each OAuth client is given only the scopes it needs | v5.0.0-10.3.1, v5.0.0-10.3.2, v5.0.0-10.4.11 | F01 | Token tests, Keycloak client review | 1 |
| SR-10 | Request bodies accept only the documented fields; unknown fields such as `status` are rejected, so a caller cannot set values the server owns | v5.0.0-15.3.3 | T01 | Contract tests | 1 |
| SR-11 | Money-moving calls are rate-limited per client and globally, with limits documented | v5.0.0-2.4.1 | AC-08, AC-12 | Load test, gateway config | 3 |
| SR-12 | The balance check and the debit happen in one database transaction with row locks, so two concurrent transfers cannot overspend an account (already met in v1.0.0; kept as a regression test) | v5.0.0-2.3.3, v5.0.0-15.4.2 (L3) | T01 | Concurrency test | 1 |
| SR-13 | A failure during processing never completes a transfer, and a transfer taken off the queue is never lost (fail secure) | v5.0.0-16.5.3 | F10 | Chaos test on the worker | 1 |
| SR-14 | Responses set HSTS, `X-Content-Type-Options: nosniff` and `Cache-Control: no-store` for data that is not public | v5.0.0-3.4.1, v5.0.0-3.4.4, v5.0.0-14.3.2 | F07, T05 | ZAP baseline scan | 1 |
| SR-15 | Vulnerable third-party components are fixed within documented time frames (critical 7 days, high 30 days), and no deployed component is past its deadline | v5.0.0-15.1.1, v5.0.0-15.2.1 | F03, F04 | pip-audit and Trivy in CI, Renovate | 1 |

## Platform requirements (sponsor bank)

ASVS covers the application. These come from the sponsor bank's list and cover how the system is built, released and run.

| ID | Requirement | Source | Addresses | Verified by | Phase |
|---|---|---|---|---|---|
| SR-16 | Every production change is reviewed, signed and traceable to a commit, a work item and a person | Sponsor bank req. 1 | F08, T03 | `main` ruleset, Argo CD history | 0, 3 |
| SR-17 | Every production image has an SBOM and signed SLSA provenance, verified before it can run | Sponsor bank req. 2 | F04, F09, T07 | `cosign verify-attestation`, Kyverno | 2, 3 |
| SR-18 | No infrastructure exists outside reviewed code; drift is detected daily | Sponsor bank req. 5 | Incident 2, T04 | Drift report | 1 |
| SR-19 | "Make a payment" can be restored within 2 hours | Sponsor bank req. 6, FCA SYSC 15A | Incident 1 | DR drill | 4 |
| SR-20 | The mobile wallet pins the API's public key, with a backup pin | Sponsor bank req. 4 | Incident 4, T02 | mitmproxy test | 3 |
| SR-21 | No customer PII leaves the platform in an LLM prompt | UK GDPR, client AI policy | P02 | Langfuse trace review | 2 |
| SR-22 | Deployed images contain no source control metadata (`.git`) or build-only tools | v5.0.0-13.4.1 | F05 | Image scan, Dockerfile review | 2 |
| SR-23 | Containers run as a non-root user on minimal images pinned by digest, with a read-only filesystem and no added Linux capabilities | CIS Docker Benchmark, sponsor bank req. 2 (ASVS does not cover container hardening) | F05, T13 | Kyverno policy, Trivy config scan | 2 |
| SR-24 | Risky changes such as new fraud rules ship behind a feature flag and a canary that watches the block rate, with automatic rollback | Sponsor bank req. 1 | F13, T08 | Canary analysis report, flag audit log | 5 |
| SR-25 | KYC personal data is deleted automatically five years after the business relationship ends, unless another law requires it to be kept, and each deletion is logged | Money Laundering Regulations 2017 reg. 40, UK GDPR storage limitation | P03, DR-05 | Lifecycle rule policy check, deletion log | 1 |
| SR-26 | KYC documents are accessible only to the compliance role and the onboarding service, every access is logged and reviewed, they are used only for anti-money-laundering checks, and the KYC provider works under a processing agreement | v5.0.0-8.2.2, Money Laundering Regulations 2017 reg. 41, UK GDPR Art. 28 | P08, P09, DR-02, DR-06, DR-08 | Access review, audit log, signed agreement | 1 |

## Out of scope for v1.0.0

These ASVS chapters do not apply yet, and the reason is recorded so a reviewer can challenge it:

- **V5 File handling**: there is no upload in v1.0.0. KYC document upload arrives in Phase 1 and V5 is added then; the DPIA (`dpia-kyc.md`) already sets its privacy requirements (SR-25, SR-26).
- **V6 Authentication (passwords, MFA)** and **V7 Session management**: merchants are API clients using OAuth client credentials (SR-09), not browser sign-ins. Dashboard sign-in through Keycloak is reviewed against V6 and V7 when it is added.
- **V17 WebRTC**: not used.

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-24 | First draft from ASVS 5.0.0 Level 2 and the sponsor bank list | OO |
| 2026-12-24 | Added SR-23 and SR-24 for gaps found in the STRIDE review (T13, T08) | OO |
| 2026-12-24 | Added SR-25 and SR-26 from the KYC DPIA | OO |
