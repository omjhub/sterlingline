# Risk register: SterlingLine

| | |
|---|---|
| Owner | Omajuwa Okotie (OO) |
| Source of truth | Azure Boards, work item type Risk, shared query "Open risks by score" |
| This copy | Phase 1 export, 2027-01-02 (Phase 0 export: 2026-12-26). Re-exported at the end of every phase so changes are versioned in Git |

## How to read this

Threats describe what could happen to the system; risks describe what that means to the business. Each risk links to the threats, privacy threats (P) and DPIA risks (DR) behind it, and is scored no lower than the highest linked threat unless a reason is given. Score is likelihood x impact, 1 to 5 each. Risks scoring 20 or more are reviewed monthly, the rest quarterly.

**Accept** is a legitimate treatment only when it is written down, owned, time-boxed where it conflicts with an external requirement, and reviewed. R07 and R08 are accepted on purpose, with their controls stated.

## Open risks by score

| Work item | ID | Risk | L | I | Score | Treatment | Review | Linked threats | How it is treated |
|---|---|---|---|---|---|---|---|---|---|
| AB#19 | R02 | Compromised build supply chain | 5 | 5 | 25 | Reduce | 31/01/2027 | T07, T14, T26 | Hashed lockfiles, digest-pinned images and pip-audit done in Phase 1 (T07 now 15, T26 now 4); SBOM, SLSA provenance, signing and admission control still to come in Phase 2, so the score stays (SR-15, SR-17) |
| AB#18 | R01 | "Make a payment" unavailable beyond its impact tolerance | 4 | 5 | 20 | Reduce | 31/01/2027 | T03, T08, T10, T11, T29 | GitOps releases, canary with automatic rollback, autoscaling, DR with RPO 0 and tested restores (SR-16, SR-19, SR-24). Phase 1 fixed T11 only |
| AB#22 | R05 | Sponsor bank pauses Faster Payments access | 4 | 5 | 20 | Reduce | 31/01/2027 | All Phase 0 findings | Deliver the sponsor bank's requirements with evidence (SR-08, SR-16 to SR-20, SR-23, SR-24). Phase 1 evidence: `docs/phase-1-exit-check.md` |
| AB#24 | R07 | Four-eyes review not met while working alone | 4 | 5 | 20 | Accept | 31/01/2027 | T03, T36, AC-07 | Time-boxed to 31/01/2027 and not a waiver of SR-16 or sponsor bank requirement 1, which only the sponsor bank could grant. Compensating controls: signed commits, required CI and policy checks, approval on every dev apply, hostile AI review and author re-review. Closed when a person reviews |
| AB#21 | R04 | Personal data breach from storage or logs | 3 | 5 | 15 | Reduce | 31/03/2027 | T04, P01, P03, P07, DR-01, DR-03 | Phase 1: KYC storage private with a customer-managed key, blocked from going public by Conftest, Checkov and slsec, drift checked nightly (T04 now 5). Still open: PII scrubbing in logs and telemetry, deletion on schedule (SR-06, SR-25) |
| AB#29 | R12 | KYC data kept too long or reused beyond anti-money-laundering checks | 3 | 4 | 12 | Reduce | 31/03/2027 | P03, P08, P09, DR-05, DR-06 | Storage lifecycle deletes KYC blobs after 6 years (Phase 1); deletion triggered by offboarding, compliance-only access and no export path still to come (SR-25, SR-26) |
| AB#20 | R03 | Merchant funds moved without authorisation | 2 | 5 | 10 | Reduce | 31/03/2027 | T01, T16, T23, T27 | Phase 1: Keycloak tokens and ownership checks on every route (401 and 403 proved), idempotency keys, velocity limits, signed-in client identity (T01 5, T16 5, T27 8, T23 8). Impact unchanged: a bypass would still move money (SR-01, SR-04, SR-09, SR-27) |
| AB#27 | R10 | Database taken over with leaked credentials | 2 | 5 | 10 | Reduce | 31/03/2027 | T18, T19, T20 | Phase 1: password removed from the repository and rotated, secrets generated outside Git, least-privilege roles for api and worker, Redis ACLs (T19 5, T20 10, T18 8). Still open: database audit logging, TLS inside the network (SR-06, SR-08) |
| AB#32 | R15 | Issuing CA key stored on the laptop until Phase 3 | 2 | 5 | 10 | Reduce | 31/03/2027 | T33 | Key encrypted and outside the repo; moves to OpenBao in Phase 3, before staging or production rely on it |
| AB#26 | R09 | Merchant sessions hijacked through the dashboard | 2 | 4 | 8 | Reduce | 31/03/2027 | T05, T21, T22 | Phase 1: output encoding with textContent, input allow list, strict CSP, security headers, HTTPS only at the edge (T05 4, T21 3, T22 5). ZAP baseline scan in CI still to come (SR-14) |
| AB#28 | R11 | Merchant balances and payment history exposed to anyone | 2 | 4 | 8 | Reduce | 31/03/2027 | T15, P01, P05, P06 | Phase 1: authentication and ownership filtering on every read, safe error reasons (T15 now 4). Opaque account IDs still to come (SR-03) |
| AB#30 | R13 | Accepted transfers silently lost | 2 | 4 | 8 | Reduce | 31/03/2027 | T11, T24 | Phase 1: Redis Streams with acknowledgement after commit, reclaim after 60 s, dead-letter after 5 tries, sorted account locks, sweep of stranded PENDING transfers, reconciliation (T11 4, T24 5). Proved in the lab, not yet under production load |
| AB#31 | R14 | Build agent runs with sudo | 2 | 4 | 8 | Reduce | 31/03/2027 | T32 | Not done in Phase 1: the dedicated non-sudo agent user moves to Phase 2, when the agent is rebuilt. Until then the agent runs only this repository's pipelines, forks are disabled, and it is rebuilt from cloud-init if in doubt |
| AB#23 | R06 | Azure DevOps or HCP Terraform token used by Terraform leaked | 2 | 3 | 6 | Reduce | 31/03/2027 | none | 7-day and 30-day expiry, least scopes, Keychain only. Step 8: pipelines use workload identity federation, so no pipeline holds an Azure secret (ADR-0004); the PAT remains only for `platform/` on the Mac |
| AB#25 | R08 | Lab cluster differs from a real data centre | 3 | 2 | 6 | Accept | 31/03/2027 | none | Accepted: differences documented in ADRs |

**Phase 1 changes.** R03, R04, R09, R10, R11 and R13 were rescored because their controls now exist and are evidenced (`docs/evidence/phase-1/`). Each stays no lower than its highest linked threat after Phase 1 (`threat-model/phase-1-rereview.md`). Impact is unchanged for every risk: controls lowered how likely each is, not how much harm it would do. R03, R10 and R04 fell below 20, so they move from monthly to quarterly review. R03 (AB#20), R04 (AB#21), R06 (AB#23) and R10 (AB#27) had been closed in Boards when their fixes merged; they were reopened, because a risk is closed only when it no longer applies, not when one control ships.

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-25 | Phase 0 register: R01 to R08 from the plan, R09 to R13 from the threat model and DPIA | OO |
| 2026-12-26 | Added R14 and R15 from Step 8 | OO |
| 2026-12-26 | Phase 0 hostile review: R02, R04, R05 and R07 raised to match linked threats; R07 time-boxed; R15 impact raised; treatments linked to SR-27 to SR-31 | OO |
| 2026-12-29 | R06 treatment updated: pipelines sign in with workload identity federation (Phase 1 Step 8) | OO |
| 2027-01-02 | Phase 1 export: R03, R04, R09, R10, R11, R13 rescored on evidence; R03, R04, R06, R10 reopened in Boards; R14 carried to Phase 2; R07 linked to T36 | OO |
