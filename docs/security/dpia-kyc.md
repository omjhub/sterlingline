# DPIA: KYC identity data

| | |
|---|---|
| Organisation | SterlingLine Payments Ltd (fictional client engagement) |
| Processing | Collecting, checking and storing identity documents for merchant onboarding (KYC) |
| Author | Omajuwa Okotie (OO), DevSecOps lead |
| DPO review | OO, acting as Data Protection Officer for this exercise (no separate DPO in this engagement) |
| Status | Draft for Phase 0 review (AB#3) |
| Template | Follows the ICO's DPIA process: need, description, consultation, necessity and proportionality, risks, measures, sign-off |

> This is an engineering exercise written by a DevSecOps engineer, not legal advice. A real DPIA is owned by the controller and reviewed by its DPO and legal team.

## Why this DPIA is written now

KYC document upload is not in v1.0.0; it is built in Phase 1. The ICO expects a DPIA before the processing starts, so this assessment shapes how the upload, storage and access are built, rather than being written after the fact. It is reviewed again when the Phase 1 build is complete.

## 1. Need for a DPIA

- Large-scale processing of identity documents (passports, driving licences) for anti-money-laundering checks.
- Identity documents enable identity fraud if exposed, so the risk to individuals is high.
- SterlingLine has already exposed KYC files once, in publicly readable storage (incident 2).
- The processing uses a third-party KYC provider and may involve automated checks, including face matching.

## 2. Nature of the processing

| Question | Answer |
|---|---|
| Whose data | Directors, beneficial owners and sole traders of merchant businesses. A limited company is not a person, but the people behind it are |
| What data | Name, date of birth, home address, identity document image (passport or driving licence), proof of address, selfie for liveness check if the provider uses one, check results |
| Source | Uploaded by the merchant during onboarding; results returned by the KYC provider |
| Where stored | Private object storage in SterlingLine's Azure tenant (UK South), created only through Terraform (Phase 1); check results in PostgreSQL |
| Who can access | The compliance team, through an audited admin route; the KYC provider as processor. Engineers have no routine access |
| Shared with | KYC provider (processor, under contract); the FCA or law enforcement only when legally required |
| How long | Five years after the business relationship ends, then deleted (section 3) |

## 3. Scope

| | |
|---|---|
| Volume | About 12,000 merchant businesses, so roughly 15,000 to 25,000 individuals (several people per business) |
| Data categories | Identity data; contact data; document images. A document photo becomes **special category biometric data** if it is used for face matching to identify someone (UK GDPR Article 9); the provider's method decides this and is checked in consultation (section 4) |
| Possible criminal offence data | Sanctions and politically exposed person screening can return criminal offence data (Article 10); results are stored only as pass, refer or fail, with detail kept by the provider |
| Retention | The Money Laundering Regulations 2017, regulation 40, require identification records to be kept for five years after the business relationship ends, and personal data to be deleted after that period unless another law requires it to be kept |
| Geography | UK; any provider processing outside the UK needs an adequacy regulation or a transfer risk assessment |

## 4. Context and consultation

- **Expectations**: merchants expect identity documents to be strictly private and used only for checks they agreed to.
- **History**: one prior exposure (incident 2) means regulators and merchants will expect strong controls.
- **People affected**: some are sole traders, for whom a breach is a personal, not just business, harm.
- **Consultation**:
  - Compliance team: confirm which documents the checks actually need.
  - KYC provider: confirm face-matching method, storage location, retention and sub-processors; sign a processing agreement (Article 28).
  - Security: this DPIA links to the threat model (`threat-model/linddun.md`) and requirements (`requirements.md`).
  - Merchants: privacy notice tested with a small group during Phase 1.

## 5. Purpose and lawful basis

- **Purpose**: verify merchant identity and screen for money laundering and terrorist financing, as the Money Laundering Regulations 2017 require.
- **Lawful basis**: legal obligation, UK GDPR Article 6(1)(c).
- **Purpose limitation**: regulation 41 of the same regulations allows personal data obtained for these checks to be processed only for preventing money laundering or terrorist financing. It must not be reused for marketing, analytics or training models.
- **Special category basis**, if face matching is used: substantial public interest (Article 9(2)(g)) with the Data Protection Act 2018 Schedule 1 condition for preventing fraud and regulatory requirements, plus an appropriate policy document. To confirm with legal.

## 6. Necessity and proportionality

- Collect only what the checks need: one identity document and one proof of address. No copies of full bank statements beyond the address page.
- Store document images once, in one place. No copies in logs, traces, analytics, support tickets, email or LLM prompts.
- The API stores the provider's result (pass, refer, fail) and a reference, not the raw screening detail.
- Access is by role, for a reason, and logged.
- Data is deleted automatically when retention ends.
- Merchants are told what is collected, why, for how long, and who the provider is (privacy notice), and can exercise their rights, within the limits the regulations allow.

## 7. Risks to individuals

Likelihood: remote, possible or probable. Severity: minimal, significant or severe. Each risk links to a LINDDUN privacy threat in `threat-model/linddun.md`.

| ID | Risk (harm to people) | Likelihood | Severity | Overall | LINDDUN |
|---|---|---|---|---|---|
| DR-01 | Documents exposed in publicly readable storage, enabling identity fraud against directors and sole traders | Probable (it has happened before) | Severe | **High** | P07 |
| DR-02 | Staff without a need view or copy documents | Possible | Significant | Medium | P08 |
| DR-03 | Personal data written into logs and traces, then copied to systems with wider access | Probable (no scrubbing today) | Significant | **High** | P01 |
| DR-04 | Document details or personal data sent to an external AI provider in a prompt | Possible | Significant | Medium | P02 |
| DR-05 | Documents kept after the five-year period, increasing exposure for no purpose | Probable (no deletion exists) | Significant | **High** | P03 |
| DR-06 | KYC data reused for marketing, analytics or model training, against regulation 41 | Possible | Significant | Medium | P09 |
| DR-07 | Documents intercepted in transit between SterlingLine and the provider | Remote | Severe | Medium | P07 |
| DR-08 | The provider stores data longer, elsewhere or for its own purposes | Possible | Significant | Medium | P03, P07 |

## 8. Measures

Each measure links to a requirement in `requirements.md`, so it is built and tested like any other control.

| Risk | Measure | Requirement | Residual risk |
|---|---|---|---|
| DR-01 | Private storage created only by Terraform; public access disabled; Checkov and Conftest block a public bucket in the pull request; daily drift detection; customer-managed encryption key in Key Vault | SR-18 | Low |
| DR-02 | Compliance role only; access through an audited admin route; every document view logged and alerted on unusual volume; quarterly access review | SR-26 | Low |
| DR-03 | No personal data in logs; PII scrubbing in the OpenTelemetry collector; pseudonymous IDs in telemetry | SR-06 | Low |
| DR-04 | All LLM calls go through the gateway, which redacts personal data and blocks KYC fields; Langfuse traces reviewed | SR-21 | Low |
| DR-05 | Lifecycle rule deletes documents five years after the relationship ends; deletion logged; policy check that the rule exists | SR-25 | Low |
| DR-06 | KYC storage reachable only from the onboarding service and compliance role; data catalogue marks it "AML only"; no export to analytics | SR-26 | Low |
| DR-07 | TLS 1.2 or higher to the provider, certificate validated; documents sent directly, never by email | SR-08 | Low |
| DR-08 | Processing agreement (Article 28) covering location, retention, sub-processors and deletion; due-diligence review yearly | SR-26 | Low |

## 9. Sign-off

| Item | Outcome |
|---|---|
| Measures approved by | OO (DevSecOps lead) |
| Residual risk | Low for all risks once the measures are in place. No high residual risk remains, so prior consultation with the ICO is not needed. If any measure is not delivered, the related risk stays high and this changes |
| DPO comment (OO acting as DPO) | Proceed with the Phase 1 build on condition that SR-18, SR-25 and SR-26 are proven before any real document is stored. Confirm the provider's face-matching method and the special category condition with legal before go-live |
| Integrated into | Phase 1 backlog (KYC upload, storage module, lifecycle rule), threat model (P01 to P09), requirements (SR-06, SR-08, SR-18, SR-21, SR-25, SR-26) |
| Review | When the Phase 1 KYC build is complete, then yearly or on any change to the provider, data or storage |

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-24 | First draft, written before the KYC processing is built | OO |
