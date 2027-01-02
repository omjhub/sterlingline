# Threat model: SterlingLine

The threat model of SterlingLine as received from the client (v1.0.0), before any fixes, and its re-review at the end of each phase. It decides what gets fixed first and why.

**Current status (end of Phase 1, 2027-01-02):** see `phase-1-rereview.md`. The v1.0.0 files below are kept unchanged as the baseline.

## What is here

| File | What it is |
|---|---|
| `dfd-level-0.png` | Context diagram: SterlingLine as one box, and the people and systems it talks to |
| `dfd-level-1.png` | Inside v1.0.0: containers, data stores, flows and trust boundaries |
| `dfd-level-1-phase-1.png` | Inside SterlingLine after Phase 1: Keycloak, the TLS edge, the Azure estate and the delivery pipeline |
| `phase-1-rereview.md` | Every v1.0.0 threat rescored after Phase 1 with its evidence, and 4 new threats (T34 to T37) from the new components |
| `sterlingline.json` | The Threat Dragon model behind both diagrams, with every threat attached to its element |
| `stride.md` | 27 STRIDE threats in v1.0.0 (plus 6 for things not built yet), scored, each linked to a control and a requirement |
| `linddun.md` | 9 privacy threats (LINDDUN) for flows that carry personal data, linked to the KYC DPIA (`../dpia-kyc.md`) |
| `stride-gpt-input.md` | The system description given to STRIDE GPT |
| `stride-gpt-report.md` | STRIDE GPT's output (Gemini 3.8 Flash), kept as evidence |
| `stride-gpt-report.run.json` | Run record: tool version, model and time (no keys) |

## Highest threats in v1.0.0 (baseline)

| ID | Threat | Score |
|---|---|---|
| T01 | Anyone can move money from any account (no authentication) | 25 |
| T07 | A hijacked dependency or base image enters the build | 25 |
| T15 | Anyone can read every merchant's balances and payment history | 20 |
| T16 | A captured transfer is replayed and pays out twice | 20 |
| T19 | The database password is in the repository | 20 |

After Phase 1 the highest are T02 (20), then T07, T08, T09 and T29 (15 each); see `phase-1-rereview.md`.

## How it was built

1. Diagrams drawn from the code (`docker-compose.yml`, the services, `nginx.conf`) and the client brief.
2. STRIDE applied per element and per flow crossing a trust boundary; LINDDUN applied to personal-data flows.
3. Threats drafted with Claude, checked against STRIDE GPT (Gemini), then challenged in a hostile review by Gemini (`../phase-0-review.md`). Every AI line was verified against the code; the AI review record in `stride.md` shows what was kept, changed and rejected.
4. Every threat links to a requirement in `../requirements.md`. Threats with no requirement exposed gaps, closed by SR-23, SR-24 and SR-27 to SR-31.

## How to open and update it

- Open `sterlingline.json` in [OWASP Threat Dragon](https://www.threatdragon.com) (Open an existing threat model). Red elements have threats; click one to see them.
- When the system changes, update the model, re-export both diagrams, and update `stride.md` in the same pull request.
- Reviewed at the end of each phase and before any major change.

## Related

- Security requirements: `../requirements.md`
- Abuse cases: `../abuse-cases.md`
- Intake findings: `../../engagement/00-intake-assessment.md`
- Work items: AB#2 (threat model), AB#3 (Phase 0 documentation)
