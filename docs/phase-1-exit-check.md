# Phase 1 exit check

| | |
|---|---|
| Date | 2027-01-02 |
| Checked by | Omajuwa Okotie (OO) |
| Epic | AB#34 |
| Evidence | `docs/evidence/phase-1/` (numbers below), captions in its README |

Phase 1 passes when every line below is true and evidenced.

| # | Exit criterion | Result | Evidence |
|---|---|---|---|
| 1 | The code review report, with the tools comparison and checklist, is published | Pass: `docs/security/code-review-v1.0.0.md` | 01 to 04, scanner outputs |
| 2 | Unauthenticated transfer gives 401; cross-merchant transfer gives 403 | Pass | 05, 08 |
| 3 | Stored XSS renders as plain text, and the CSP header is set | Pass | 10, 11 |
| 4 | pip-audit on the new images reports no known vulnerabilities | Pass | 16 (before), 17 (after) |
| 5 | Containers run as non-root; no secret in the repository; the old database password is rotated | Pass | 18, 19, 20, 42 |
| 6 | A killed worker loses no transfer; two workers do not deadlock | Pass | 23, 24, 25 |
| 7 | HTTPS only, with a certificate from your CA; port 8000 is closed | Pass | 27, 28, 29 |
| 8 | Every dev resource comes from Terraform, and plan shows no changes | Pass: dev applied only through `sterlingline-infra`; nightly drift check green | 32, 34, 47, drift runs |
| 9 | A PR making the KYC bucket public is blocked with a clear policy message | Pass: Conftest SL-001, Checkov CKV_AZURE_34 and slsec SLS-003 | 48, 49, 50, 55 |
| 10 | Drift detection opens a work item | Pass | 51, 52 |
| 11 | Evidence for every item is in `docs/evidence/phase-1/` | Pass: `scripts/check-evidence.sh` reports every file captioned | README |

## Carried forward, not blocking Phase 1

| Item | Why it is open | Where it goes |
|---|---|---|
| R07 / AB#24: human review of Phase 0 and 1 | One engineer; time-boxed acceptance to 31/01/2027 | Reviewer booked for January |
| R14 / AB#31: build agent user has sudo | Planned for Phase 1, not done | Phase 2, when the agent is rebuilt |
| CR-10: Confirmation of Payee result ignored | Reported (not blocking) by the custom Semgrep rule | Phase 2 |
| CR-11, F13 | Scheduled later in the plan | Phase 2 and Phase 5 |
| Load test still targets port 8000 without a token | Port 8000 is closed since Step 6 | Phase 3, with rate limits |
| Azure Policy deny for public blob access at subscription level | Pipeline gates cover Terraform; policy would cover the portal too | Phase 2 |
| Dependabot: orjson, ecdsa, wcmatch in pipeline tools | No usable fix upstream | Review dates in `docs/security/tooling-vulnerabilities.md` |

## Interview questions to practise

- How did you decide what to fix first?
- Why is authorisation harder to test than authentication?
- Why does a stream need an idempotent consumer?
- Why is state per environment?
- What does your Conftest policy check that Checkov does not?
