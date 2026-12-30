# Risk register: SterlingLine

| | |
|---|---|
| Owner | Omajuwa Okotie (OO) |
| Source of truth | Azure Boards, work item type Risk, shared query "Open risks by score" |
| This copy | Phase 0 export, 2026-12-26. Re-exported at the end of every phase so changes are versioned in Git |

## How to read this

Threats describe what could happen to the system; risks describe what that means to the business. Each risk links to the threats, privacy threats (P) and DPIA risks (DR) behind it, and is scored no lower than the highest linked threat unless a reason is given. Score is likelihood x impact, 1 to 5 each. Risks scoring 20 or more are reviewed monthly, the rest quarterly.

**Accept** is a legitimate treatment only when it is written down, owned, time-boxed where it conflicts with an external requirement, and reviewed. R07 and R08 are accepted on purpose, with their controls stated.

## Open risks by score

| Work item | ID | Risk | L | I | Score | Treatment | Review | Linked threats | How it is treated |
|---|---|---|---|---|---|---|---|---|---|
| AB#19 | R02 | Compromised build supply chain | 5 | 5 | 25 | Reduce | 31/01/2027 | T07, T14, T26 | Hashed lockfiles, SCA in CI, SBOM, SLSA provenance, signing, admission control (SR-15, SR-17) |
| AB#20 | R03 | Merchant funds moved without authorisation | 5 | 5 | 25 | Reduce | 31/01/2027 | T01, T16, T23, T27 | Authentication, ownership checks, idempotency keys, fraud velocity rules, authorisation tests (SR-01, SR-04, SR-09, SR-27) |
| AB#18 | R01 | "Make a payment" unavailable beyond its impact tolerance | 4 | 5 | 20 | Reduce | 31/01/2027 | T03, T08, T10, T11, T29 | GitOps releases, canary with automatic rollback, autoscaling, DR with RPO 0 and tested restores (SR-16, SR-19, SR-24) |
| AB#21 | R04 | Personal data breach from storage or logs | 4 | 5 | 20 | Reduce | 31/01/2027 | T04, P01, P03, P07, DR-01, DR-03 | Private-by-default storage with policy gates, deletion on schedule, PII scrubbing in telemetry (SR-06, SR-18, SR-25, SR-28) |
| AB#22 | R05 | Sponsor bank pauses Faster Payments access | 4 | 5 | 20 | Reduce | 31/01/2027 | All Phase 0 findings | Deliver the sponsor bank's requirements with evidence (SR-08, SR-16 to SR-20, SR-23, SR-24) |
| AB#24 | R07 | Four-eyes review not met while working alone | 4 | 5 | 20 | Accept | 31/01/2027 | T03, AC-07 | Time-boxed to 31/01/2027 and not a waiver of SR-16 or sponsor bank requirement 1, which only the sponsor bank could grant. Compensating controls: signed commits, required CI, hostile AI review and author re-review recorded in phase-0-review.md. Closed when a person reviews |
| AB#27 | R10 | Database taken over with leaked credentials | 4 | 5 | 20 | Reduce | 31/01/2027 | T18, T19, T20 | Remove and rotate the password, least-privilege DB roles, Redis ACLs, network rules, audit logging (SR-06, SR-07, SR-08, SR-31) |
| AB#28 | R11 | Merchant balances and payment history exposed to anyone | 5 | 4 | 20 | Reduce | 31/01/2027 | T15, P01, P05, P06 | Authentication and ownership filtering on every read, opaque account IDs, safe error reasons (SR-01, SR-03, SR-05) |
| AB#26 | R09 | Merchant sessions hijacked through the dashboard | 4 | 4 | 16 | Reduce | 31/03/2027 | T05, T21, T22 | Output encoding, input allow list, CSP, security headers, external TLS (SR-02, SR-03, SR-08, SR-14) |
| AB#29 | R12 | KYC data kept too long or reused beyond anti-money-laundering checks | 3 | 4 | 12 | Reduce | 31/03/2027 | P03, P08, P09, DR-05, DR-06 | Deletion triggered by offboarding, compliance-only access, no export path (SR-25, SR-26) |
| AB#30 | R13 | Accepted transfers silently lost | 3 | 4 | 12 | Reduce | 31/03/2027 | T11, T24 | Acknowledged queue, fixed lock order, daily reconciliation (SR-12, SR-13) |
| AB#32 | R15 | Issuing CA key stored on the laptop until Phase 3 | 2 | 5 | 10 | Reduce | 31/03/2027 | T33 | Key encrypted and outside the repo; moves to OpenBao in Phase 3, before staging or production rely on it |
| AB#31 | R14 | Build agent runs with sudo | 2 | 4 | 8 | Reduce | 31/03/2027 | T32 | Dedicated non-sudo agent user in Phase 1; agent rebuilt from cloud-init if in doubt |
| AB#23 | R06 | Azure DevOps or HCP Terraform token used by Terraform leaked | 2 | 3 | 6 | Reduce | 31/03/2027 | none | 7-day and 30-day expiry, least scopes, Keychain only. Step 8: pipelines use workload identity federation, so no pipeline holds an Azure secret (ADR-0004); the PAT remains only for `platform/` on the Mac |
| AB#25 | R08 | Lab cluster differs from a real data centre | 3 | 2 | 6 | Accept | 31/03/2027 | none | Accepted: differences documented in ADRs |

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-25 | Phase 0 register: R01 to R08 from the plan, R09 to R13 from the threat model and DPIA | OO |
| 2026-12-26 | Added R14 and R15 from Step 8 | OO |
| 2026-12-26 | Phase 0 hostile review: R02, R04, R05 and R07 raised to match linked threats; R07 time-boxed; R15 impact raised; treatments linked to SR-27 to SR-31 | OO |
| 2026-12-29 | R06 treatment updated: pipelines sign in with workload identity federation (Phase 1 Step 8) | OO |
