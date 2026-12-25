# LINDDUN privacy threats: SterlingLine v1.0.0

STRIDE protects the system; LINDDUN protects the people whose data it holds. This covers every flow that carries personal data: merchant names, balances, transfer history, logs and KYC documents.

**Review status: AI-drafted (Claude), reviewed by OO.**

| ID | LINDDUN | Where | Threat | Control | Requirement | Phase | Source |
|---|---|---|---|---|---|---|---|
| P01 | Linking | api, logs | GET /transfers and plain logs link every payment to a named merchant | Ownership filtering (SR-01); pseudonymous IDs in telemetry; PII scrubbing in the OpenTelemetry collector | SR-01, SR-06 | 1, 4 | plan; AC-10 |
| P02 | Data disclosure | LLM gateway (Phase 2) | Customer data is sent to an LLM inside prompts | Redaction at the LLM gateway; no raw PII leaves the platform; covered in the DPIA | SR-21 | 2 | plan |
| P03 | Non-compliance | KYC storage | KYC files are kept longer than the retention policy allows | Lifecycle rules on the storage, enforced by policy; retention set in the DPIA | SR-25 | 1 | plan |
| P04 | Unawareness | worker (fraud check) | Customers are not told AI is used in fraud decisions | Notice in the app; human review of every AI-flagged block | SR-21 | 5 | plan |
| P05 | Detecting | api, worker | Anyone can learn whether an account ID exists, because a transfer to an unknown account comes back FAILED with reason 'unknown account' | Authentication first (SR-01); generic failure reasons to non-owners | SR-01, SR-05 | 1 | analyst review of worker/main.py |
| P06 | Identifying | api | Account IDs are short and sequential (ACC001, ACC002), so they can be enumerated and matched to merchant names | Non-guessable account identifiers; ownership checks | SR-01, SR-03 | 1 | analyst review of seed data |
| P07 | Data disclosure | KYC storage (Level 0) | KYC documents readable from a public bucket | Private storage, Checkov and Conftest gates, drift detection | SR-18 | 1 | plan; incident 2; T04 |
| P08 | Data disclosure | KYC storage, admin access | Staff without a need view or copy identity documents | Compliance role only, audited access route, access logging and review | SR-26 | 1 | DPIA (DR-02) |
| P09 | Non-compliance | KYC data, analytics | KYC data reused for marketing, analytics or model training, which regulation 41 of the Money Laundering Regulations 2017 does not allow | KYC storage reachable only by onboarding and compliance; marked AML-only; no export | SR-26 | 1 | DPIA (DR-06) |

Categories not raised: **Non-repudiation** (customers cannot dispute a transfer) needs a dispute process the client has not designed yet; it is noted for the DPIA in Step 6.
