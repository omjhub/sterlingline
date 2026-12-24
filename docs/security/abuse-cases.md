# Abuse cases: SterlingLine Payments Platform

| | |
|---|---|
| Owner | Omajuwa Okotie (OO), DevSecOps lead |
| System | SterlingLine v1.0.0 |
| Status | Draft for Phase 0 review (work item AB#3) |

## How to read this

An abuse case is a user story from the attacker's side: "As an attacker, I want to ..., so that ...". Each one names a real way SterlingLine could be attacked today, and the security requirement (SR) in `requirements.md` that stops it. An abuse case with no requirement against it is a gap.

**Today** says whether the attack works on v1.0.0 now: **Works** (proved or plainly possible), **Partly** (some protection exists), or **Blocked**.

## Abuse cases

| ID | Abuse case | Today | Stopped by |
|---|---|---|---|
| AC-01 | As an outside attacker, I want to move money from any merchant's account by calling the API directly, so that I can steal funds | Works (proved in Step 3.1, Screenshot 09) | SR-01, SR-09 |
| AC-02 | As a malicious merchant, I want to read or move another merchant's money by changing the account ID in my request, so that I can steal from a competitor | Works | SR-01 (object-level authorisation) |
| AC-03 | As an attacker, I want to replay a captured transfer request, so that it pays out twice | Works | SR-04 |
| AC-04 | As an attacker, I want to plant script in a transfer field, so that it runs in other merchants' browsers and steals their sessions | Works (proved in Step 3.1, Screenshot 10) | SR-02, SR-03 |
| AC-05 | As an attacker on public Wi-Fi, I want to intercept wallet traffic, so that I can read tokens | Works (plain HTTP) | SR-08, SR-20 |
| AC-06 | As an attacker, I want to publish a malicious package version, so that it runs inside SterlingLine's build | Works (no lockfile or hashes) | SR-15, SR-17 |
| AC-07 | As an insider, I want to deploy a change without review, so that nobody notices | Partly (blocked on GitHub since Step 2; manual SSH releases still possible) | SR-16 |
| AC-08 | As an attacker, I want to flood the API on payday, so that genuine payments fail | Works | SR-11, autoscaling (Phase 3 to 4) |
| AC-09 | As an attacker, I want to trick the AI copilot with text hidden in a runbook, so that it takes a harmful action | Not yet built (Phase 5) | Read-only tools, human approval (Phase 5) |

## Additional abuse cases (AI-drafted)

Drafted with an LLM (Claude) from the README, the API route list and the intake findings, then checked against the code. Each row is kept only if it is realistic for SterlingLine and can be explained without the AI.

**Review status: AI-drafted, to be reviewed by OO.** Change this line to "AI-drafted, reviewed by OO" only after checking every row yourself.

| ID | Abuse case | Today | Stopped by |
|---|---|---|---|
| AC-10 | As an outside attacker, I want to call `GET /api/v1/accounts` and `GET /api/v1/transfers`, so that I can harvest every merchant's name, balance and payment history without moving any money | Works (both routes are open and return all merchants) | SR-01, SR-06 |
| AC-11 | As an attacker, I want to send an amount larger than the database can store, so that the API returns a 500 and I learn how the service fails | Works (F12) | SR-03, SR-05 |
| AC-12 | As a fraudster, I want to split a large payment into many transfers just under the single-transfer limit, so that the fraud check never blocks it | Works (only a per-transfer limit exists) | SR-11, a velocity rule in the fraud service |
| AC-13 | As an attacker, I want to call `/readyz` while the database is down, so that the error text tells me internal hostnames and database role names | Works (F11) | SR-05 |
| AC-14 | As an attacker, I want to read the database password from the public repository or a container image, so that I can change balances directly in the database | Works (F06) | SR-07, SR-22 |
| AC-15 | As an attacker, I want to send a known Starlette exploit to the API, so that I can crash it or bypass request handling | Works (F03, seven published advisories) | SR-15 |
| AC-16 | As an attacker, I want to add `"status": "COMPLETED"` to a transfer request, so that the money moves without the worker's checks | Blocked today (the API model ignores unknown fields), kept as a regression test | SR-10 |
| AC-17 | As a malicious merchant, I want to send two transfers at the same moment from an account that can only cover one, so that I spend money I do not have | Blocked today (row locks in the worker), kept as a regression test | SR-12 |

## Rejected suggestions

The LLM also proposed these. They were left out because they do not apply to SterlingLine, and recording why shows the review was real:

- **SQL injection through the account ID**: every query uses parameters (`%s` placeholders in psycopg), so injected text is treated as data.
- **Password brute force on merchant login**: there is no password login in v1.0.0. Revisit when dashboard sign-in is added.
- **Malicious file upload**: there is no upload in v1.0.0. Revisit in Phase 1 with KYC uploads.

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-24 | AC-01 to AC-09 from the Phase 0 plan; AC-10 to AC-17 AI-drafted for review | OO |
