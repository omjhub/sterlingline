# Phase 0 review record

| | |
|---|---|
| Scope | Requirements, abuse cases, threat model (diagrams, STRIDE, LINDDUN, STRIDE GPT comparison), KYC DPIA, risk register |
| Author | Omajuwa Okotie (OO) |
| Work items | AB#2 (Phase 0), AB#3 (documentation), AB#24 (R07) |
| Status | **Human review outstanding.** Fallback review done; R07 stays open until a person reviews |

## Why a fallback was used

Phase 0 requires someone other than the author to review the requirements and threat model, because an author misses their own blind spots. During the festive period no second engineer was available. Rather than record a review that did not happen, the fallback in the Phase 0 guide was used and the gap is tracked in risk R07.

## Review 1: hostile AI review

| | |
|---|---|
| Date | 26/12/2026 |
| Reviewer | Gemini (model: as shown in AI Studio), prompted as a hostile bank security reviewer (`phase-0-review-prompt.md`) |
| Why a different model | Most documents were drafted with Claude; a different model avoids the author's tool reviewing its own output |
| Input | The six documents and the Level 1 diagram; no secrets (all data is synthetic) |

| # | Reviewer point (summary) | File | Response | Change made |
|---|---|---|---|---|
| R1 | Data tier box is not a real network boundary | dfd-level-1, stride | Accepted | Boundary relabelled "logical only"; network exposure section added to stride.md |
| R2 | Missing return flows; arrows look crossed; config arrows unclear | dfd-level-1 | Partly accepted | Response flow api to client added. Crossed arrows and config routing are layout, not model errors (each flow is labelled in the model); tidied when re-exporting. Redis has no config to show |
| R3 | No logs store, upstream sources or admin access | dfd-level-1 | Accepted | Added container logs store, packages and base images actor (T07 moved onto that flow), admin access flow |
| R4 | No threat for fraud structuring (AC-12) | stride | Accepted | T27 and SR-27 added |
| R5 | No threats on the nginx to api proxy; CSRF | stride | Partly accepted | T28 added at low score: header spoofing and CSRF only matter once rate limits and cookie sign-in exist |
| R6 | No backup or ledger-loss threat; T13 only on web | stride | Accepted | T29 added (no backups exist, only a Docker volume); T13 widened to web, api and worker |
| R7 | Future AI and KYC threats missing while some Level 0 items are included | stride | Accepted | Second table renamed "Threats to things not built yet"; T30 to T33 added; scope paragraph explains T02 and T04 |
| R8 | R07 cannot simply accept a sponsor bank requirement; score lower than T03 | risk-register | Partly accepted | Impact raised to 5 (score 20, monthly review) and time-boxed to 31/01/2027, stated as not a waiver of SR-16. Kept as Accept because no reviewer exists to reduce it with; closing it needs a person |
| R9 | T16 replay understated | stride | Accepted | Impact 5, score 20 |
| R10 | T22 plain HTTP understated | stride | Partly accepted | Impact raised to 5 (script injection bypasses browser controls). Likelihood kept at 3: needs a network position |
| R11 | T24 deadlock understated | stride | Partly accepted | Impact raised to 5 and marked a release blocker before a second worker runs. Likelihood kept at 2 because v1.0.0 runs one worker |
| R12 | T25 stored DoS understated | stride | Accepted | Impact 4, score 12 |
| R13 | T08 bad fraud rule understated | stride | Accepted | Impact 5, score 15 |
| R14 | R05 likelihood complacent | risk-register | Partly accepted | Likelihood raised to 4 (score 20). Not 5: a pause is likely without action, not certain |
| R15 | R15 CA key impact understated | risk-register | Accepted | Impact 5; T33 added; move to OpenBao before staging or production rely on it |
| R16 | DR-08 residual too low on a contract alone | dpia-kyc | Accepted | Residual Medium until provider controls are verified |
| R17 | SR-03 not testable; conflicts with P06 | requirements | Accepted | Amount 1 to 25,000,000 pence (the fraud service limit), reference 140 characters, every string bounded, opaque account IDs |
| R18 | SR-11 not testable; no velocity requirement | requirements | Accepted | Starting limits set, reads and health checks included; SR-27 added |
| R19 | SR-15 severity source and scope unclear | requirements | Accepted | CVSS v4, CISA KEV within 48 hours, image layers in scope, compensating controls |
| R20 | SR-18 does not require private, encrypted storage | requirements | Accepted | SR-28 added; DR-01 linked to it |
| R21 | SR-19 has no RPO, immutability or reconciliation | requirements | Accepted | RPO 0 for committed transfers, immutable separate backups, reconciliation before reopening |
| R22 | SR-21 only detects leaks after the fact; P04 and AC-09 have no requirement | requirements | Accepted | Pre-egress redaction tests; SR-29 and SR-30 added |
| R23 | SR-24 has no threshold | requirements | Accepted | Rollback if block rate exceeds baseline by 2 points over 10 minutes, within 5 minutes |
| R24 | SR-25 and SR-26 incomplete | requirements | Accepted | Event-triggered deletion across storage, PostgreSQL and provider; SR-26 covers check results, alerts, quarterly review |
| R25 | T18, T20 and T24 controls not in any requirement | requirements | Accepted | SR-31 added; lock order in SR-12; reconciliation in SR-13 |
| R26 | Attack path: api pivot to Redis and PostgreSQL; protections phased too late | requirements, stride | Accepted | External TLS, secret removal and rotation, non-root containers and DB roles moved to Phase 1; network exposure section added |
| R27 | Author cannot act as DPO; ICO consultation waived on unbuilt controls | dpia-kyc | Accepted | DPO review pending an independent reviewer; ICO consultation conditional at go-live |
| R28 | PEP is not Article 10 data; Article 10 basis missing; Schedule 1 paragraph | dpia-kyc | Accepted | Corrected; Article 10 basis added; paragraphs 10 and 12 named for legal to confirm |
| R29 | Regulations 40 and 41 stated incompletely | dpia-kyc | Accepted | Occasional transactions, exceptions and the ten-year limit added; regulation 41 exceptions noted |
| R30 | Client credentials cannot serve a browser; T05 assumes sessions | requirements, stride | Accepted | SR-09 splits machine clients (client credentials) from the dashboard (authorization code with PKCE); T05 reworded; V6 and V7 in scope from Phase 1 |
| R31 | Root in a container is not root on the host | stride | Accepted | T13 reworded |
| R32 | SR-02 conflates textContent with encoding; SR-19 understates SYSC 15A; verify ASVS IDs | requirements | Partly accepted | SR-02 and SR-19 reworded. ASVS IDs were already checked against the official v5.0.0 release in OWASP's repository; no change |
| R33 | Risk scores lower than linked threat scores | risk-register | Accepted | R02, R04, R05 and R07 raised; rule stated in the register |
| R34 | T19 ignores that the database is not published | stride | Accepted | Precondition stated in T19 |
| R35 | AI review record counts wrong; LINDDUN origin wrong | stride, linddun | Accepted | Counts corrected; LINDDUN origin line rewritten |
| R36 | abuse-cases.md still marked unreviewed | abuse-cases | Accepted | Marked reviewed; AC-12 and AC-10 mappings fixed |
| R37 | KYC go-live conditions need Phase 3 controls | requirements, dpia-kyc | Accepted | External TLS and secret removal in Phase 1; listed as go-live conditions |
| R38 | Broken traceability links | all | Accepted | Addresses and treatment columns completed; T32 and T33 added for R14 and R15; SR-26 covers PostgreSQL results |

Counts: 38 points raised; 31 accepted; 7 partly accepted (reason given); 0 rejected. Full answer: `phase-0-review-gemini.md`.

**What this review proved**: it found real gaps the drafting and the STRIDE GPT run missed, including a conflict of interest in the DPIA sign-off, requirements that could not be tested, and protections scheduled too late. That is the reason Phase 0 needs an independent review, and the reason R07 stays open until a person does one.

## Review 2: author re-review after 24 hours

| | |
|---|---|
| Date | (at least 24 hours after Review 1) |
| Reviewer | OO |

Checklist:

- [ ] Every element and flow in the Level 1 diagram has been considered for each STRIDE letter that applies to it
- [ ] Every flow crossing a trust boundary has at least one threat
- [ ] Every threat links to a requirement, and every requirement says how it is verified
- [ ] Every abuse case is stopped by a requirement
- [ ] Every DPIA risk links to a LINDDUN threat and a requirement
- [ ] Scores are consistent between `stride.md`, `risk-register.md` and Boards
- [ ] Every AI-drafted line has been checked against the code or a primary source
- [ ] Nothing in the documents is a secret or real personal data

Findings from this re-review:

| # | Finding | Change made |
|---|---|---|
| | | |

## Outstanding

- A review by a person (second engineer, peer or mentor). When done, record their name, date, comments and resolutions here, then close R07 for Phase 0 and set `required_approvals = 1` for their review PR.

## Phase 0 exit check

| Check | Status | Evidence |
|---|---|---|
| Client code runs as received; baseline recorded | | Step 1, Screenshot 05 |
| GitHub is the source of truth; `terraform plan` shows no changes | | Step 2, Step 7.1 |
| Direct push to main rejected; unsigned commit fails the check | | Step 2.8 |
| Requirements and abuse cases written | | `requirements.md` (SR-01 to SR-26), `abuse-cases.md` |
| Diagrams, STRIDE (20 or more threats) and LINDDUN done | | `threat-model/` (24 threats, 9 privacy threats) |
| DPIA and risk register done | | `dpia-kyc.md`, `risk-register.md`, Boards |
| Lab cluster, lab VM, private CA and agent work | | Screenshots 16 to 18 |
| Second-engineer review complete, every comment resolved | **Open** | This file; R07 |
| Screenshots saved in `docs/evidence/phase-0/` | | |
