# Secure code review: SterlingLine v1.0.0

| | |
|---|---|
| Reviewer | Omajuwa Okotie (OO) |
| Date | 27/12/2026 |
| Code reviewed | `services/api/app/`, `services/worker/worker/`, `services/web/index.html`, `db/migrations/`, `docker-compose.yml` at commit `65f339d` |
| Standard | OWASP Code Review Guide; OWASP ASVS 5.0.0 Level 2 |
| Time box | 2 days |
| Work item | AB#35 (child of the Phase 1 epic) |

## Result

20 findings: 2 scoring 25, 4 scoring 15 to 20, 14 scoring below 15. The manual review found 19; **6 of them were not in the intake assessment or the threat model** (CR-03, CR-07, CR-10, CR-11, CR-12, CR-14). Semgrep and Bandit together found **none** of those 19 as the code ships, but Semgrep found one low-risk issue the review missed (CR-20). Three custom Semgrep rules written from this review now catch 5 problems in the code as shipped, with no false alarms.

## Scope and method

Manual review first, tools second, so the tools could not shape what I looked for. One transfer was traced from the HTTP request to the database commit (source to sink), then each area was checked in a fixed order: authentication and authorisation; input validation and output encoding; money logic; transactions and locking; error handling; logging; secrets and configuration; dependencies and performance. Scores use the threat model's likelihood x impact scale (1 to 25). An LLM (Claude) helped draft this report; every finding was checked against the code by the reviewer.

## Transfer data flow (source to sink)

Diagram: `docs/evidence/phase-1/01-transfer-data-flow.png`, exported from the Threat Dragon model `docs/security/threat-model/transfer-flow-v1.json`.

| Step | File and line | What happens | Untrusted input used? |
|---|---|---|---|
| 1 | `web/index.html 33-45` | The dashboard form posts `from_account`, `to_account`, `amount_gbp` (converted to pence) and `reference` | Yes: every field comes from the user |
| 2 | `api/app/main.py 55-56` | FastAPI parses the body into `TransferIn`; no caller identity exists | Yes: whole body, ownership unchecked |
| 3 | `api/app/schemas.py 7-11` | Only `amount_pence > 0` is enforced; strings are unbounded | Yes |
| 4 | `api/app/main.py 57-60` | Same-account check; optional payee check whose result is ignored | Yes: `to_account` |
| 5 | `api/app/main.py 62-67` | Row inserted as PENDING with autocommit (parameterised SQL) | Yes: stored as given |
| 6 | `api/app/main.py 68` | Transfer ID pushed to the Redis list `transfers` | No: server-generated ID |
| 7 | `worker/worker/main.py 75-78` | Worker pops the ID with BRPOP and calls `process()` | No |
| 8 | `worker/worker/main.py 20-29` | Transfer row locked; skipped unless PENDING | Indirectly: stored values |
| 9 | `worker/worker/fraud.py` | Per-transfer limit and optional rule v2 | Indirectly: amount |
| 10 | `worker/worker/main.py 36-51` | Source then destination locked; existence and balance checked | Indirectly: account IDs |
| 11 | `worker/worker/main.py 52-58` | Debit, credit and COMPLETED in one transaction, then commit | Indirectly |
| 12 | `web/index.html 25-31` | Every 3 seconds the dashboard fetches all accounts and transfers and renders them with `innerHTML` | Yes: stored values reach the browser as HTML |

## Findings

"Known" says where it was already recorded: intake finding (F), threat (T), privacy threat (P), or New.

| ID | Title | File and line | Evidence | Risk | Fix | CWE | Score | Known |
|---|---|---|---|---|---|---|---|---|
| CR-01 | No authentication on any API route | `api/app/main.py 46-92` | All four `/api/v1` routes take no credentials; Phase 0 Step 3.1 moved money with a bare curl (Screenshot 09) | Anyone on the internet moves or reads money | Keycloak tokens checked by a dependency on every route (SR-01, SR-09) | CWE-306 | 25 | F01 |
| CR-02 | No object-level authorisation | `api/app/main.py 46-81` | `from_account` is taken from the request body; `GET /accounts` and `GET /transfers` return every merchant | Even with sign-in, merchant A can move merchant B's money and read all balances | Caller's accounts from the token; 403 on others; filter every read (SR-01) | CWE-639 | 25 | F01 (partly), T15 |
| CR-09 | No idempotency on transfers | `api/app/main.py 55-70` | Every POST creates a new UUID; a client retry or a replayed request pays again | Double payments | Required `Idempotency-Key` stored with the transfer (SR-04) | CWE-837 | 20 | T16 |
| CR-15 | Database credentials hardcoded | `api/app/config.py 12-14; worker/worker/config.py 12-14; docker-compose.yml 6-7` | `postgresql://sterlingline:sterlingline@...` as a default in both services and in Compose | Anyone with the code reaches the database as superuser | Secrets from a secret store, no defaults, rotate (SR-07, SR-31) | CWE-798 | 20 | F06 |
| CR-04 | Stored XSS in the dashboard | `web/index.html 27-31` | API values inserted with `innerHTML` in template strings; proved in Phase 0 Step 3.1 (Screenshot 10) | Script runs in every merchant's browser | `textContent`, script moved to `app.js`, strict CSP (SR-02) | CWE-79 | 16 | F02 |
| CR-17 | Fraud check has no velocity limit | `worker/worker/fraud.py 4-15` | Only a per-transfer limit and the optional divisible-by-8 rule | Payments split under the limit pass unchecked (AC-12) | Count and amount limits per account over rolling windows (SR-27) | CWE-799 | 16 | T27 |
| CR-05 | No length or format limits on text fields | `api/app/schemas.py 7-11` | `from_account`, `to_account` and `reference` are unbounded `str` stored in `TEXT` columns | Stored payloads, database growth, dashboard slow-down for every merchant (T25) | Allow-list patterns, maximum lengths, `extra="forbid"` (SR-03, SR-10) | CWE-20 | 12 | F12 (partly) |
| CR-07 | Database and queue writes are not atomic | `api/app/main.py 26-27, 62-68` | `autocommit=True` commits the insert before `lpush`; if Redis is down the caller gets 500 but the row stays PENDING forever | Transfers stuck in PENDING with nobody told; the caller retries and creates a duplicate | Transactional outbox, or reconciliation of stuck PENDING rows (SR-13) | CWE-662 | 12 | New |
| CR-08 | Transfer lost if the worker stops after popping it | `worker/worker/main.py 75-78` | `brpop` removes the ID before `process()` commits; any exception or crash in between drops it | An accepted payment silently never happens | Redis Streams with acknowledgement after commit (SR-13) | CWE-754 | 12 | F10 |
| CR-10 | Confirmation of Payee result is ignored | `api/app/main.py 59-60` | `confirm_payee(t.to_account)` is called and its return value thrown away | When the real provider returns NO MATCH, the payment still goes ahead: a scam control that controls nothing | Use the result; reject or warn on anything but MATCH | CWE-252 | 12 | New |
| CR-12 | New database connection for every request | `api/app/main.py 26-27` | `psycopg.connect()` per call, no pool, no connect or statement timeout | Load spikes exhaust PostgreSQL connections; slow queries hang requests | Connection pool with limits and timeouts | CWE-770 | 12 | New |
| CR-18 | No audit trail of who did what | `api/app/main.py 69; worker/worker/main.py 79` | Logs record a transfer ID only; there is no caller identity to record | Disputes and fraud cannot be investigated (T23) | Structured security events with client ID, no PII (SR-06) | CWE-778 | 12 | T23 |
| CR-16 | Accounts locked in request order | `worker/worker/main.py 36-39` | Source locked first, then destination; two workers doing A to B and B to A deadlock | Aborted and lost transfers once workers scale (with CR-08) | Lock both accounts in sorted ID order (SR-12) | CWE-833 | 10 | T24 |
| CR-11 | Blocking payee check stalls the API | `api/app/payee_check.py 19; api/app/main.py 56` | A synchronous handler sleeps 0.5 to 2 seconds per request; FastAPI runs sync handlers in a limited thread pool | With the check on, a modest burst of transfers stalls every API route | Async client with a timeout, or move the check to the worker | CWE-400 | 9 | New |
| CR-13 | Readiness endpoint leaks internals | `api/app/main.py 41-42` | Exception text returned in the 503 body | Hostnames, roles and library details for an attacker | Generic body; details to logs (SR-05) | CWE-209 | 9 | F11 |
| CR-19 | Failure reason reveals whether an account exists | `worker/worker/main.py 42` | `reason = 'unknown account'` is shown to the sender | Account IDs can be enumerated (P05) | Generic reason to non-owners (SR-05) | CWE-204 | 9 | P05 |
| CR-06 | No upper bound on the amount | `api/app/schemas.py 10` | `amount_pence` has `gt=0` only; a value above BIGINT returns 500 | Unhandled error path; amounts above the scheme limit are accepted, then blocked later | 1 to 25,000,000 pence in the model (SR-03) | CWE-1284 | 8 | F12 |
| CR-03 | Any transfer's status readable by ID | `api/app/main.py 84-92` | `GET /transfers/{tid}` returns status and reason for any ID; only the UUID's randomness protects it | A leaked ID (logs, screenshots) exposes another merchant's transfer outcome | Return only the caller's own transfers (SR-01) | CWE-639 | 6 | New |
| CR-14 | Worker health server leaks internals | `worker/worker/health.py 31-32, 41` | Same pattern as CR-13: `str(exc)` in the 503 body; listens on all interfaces | Same as CR-13 for anyone who reaches port 8081 | Generic body; keep the port unpublished (SR-05) | CWE-209 | 6 | New |
| CR-20 | Proxy forwards the client's Host header | `web/nginx.conf 3, 12` | `server_name _` accepts any host and `proxy_set_header Host $host` passes it to the API unchecked | Low today: the API never builds links from Host. Becomes Host header injection if it ever does (password-reset links, redirects) | Explicit `server_name`, reject unknown hosts, `TrustedHostMiddleware` in the API (Step 6) | CWE-290 | 4 | New (Semgrep) |

## Tools versus manual review

Bandit 1.9.4 and Semgrep 1.190.0 were run on the same commit after the manual review, on the author's machine. Semgrep used the registry packs `p/python` and `p/owasp-top-ten` (170 rules on 21 git-tracked files, 3 findings); Bandit ran with its defaults (17 results). Raw output: `docs/evidence/phase-1/semgrep-v1.json`, `docs/evidence/phase-1/bandit-v1.json`.

| Finding | Manual | Semgrep | Bandit | Why the difference |
|---|---|---|---|---|
| CR-01, CR-02, CR-03 Authentication and authorisation | Found | Missed | Missed | Generic rules cannot know a route needs a token or who owns an account. Now caught by custom rule `sterlingline-api-route-without-auth` |
| CR-04 Stored XSS | Found | Missed as shipped | Missed (Python only) | The registry packs have no rule that reads JavaScript inside HTML. An open-source HTML rule, `insecure-document-method`, does flag it, but it is not in `p/owasp-top-ten`, and at confidence LOW it fires on any `innerHTML` without knowing the data is hostile |
| CR-05, CR-06 Validation and bounds | Found | Missed | Missed | A missing limit is an absence, not a pattern |
| CR-07, CR-08, CR-16 Atomicity, lost transfers, lock order | Found | Missed | Missed | Business and concurrency logic across two systems |
| CR-09, CR-17 Idempotency, velocity | Found | Missed | Missed | Payment-specific money logic |
| CR-10 Payee result ignored | Found | Missed | Missed | Now caught by custom rule `sterlingline-payee-check-result-ignored` |
| CR-11, CR-12 Blocking sleep, connection per request | Found | Missed | Missed | Denial of service through design; not a security pattern for either tool |
| CR-13, CR-14 Error leaks | Found | Missed | Partly: B104 flagged the all-interfaces bind on the CR-14 line, not the leak |  |
| CR-15 Hardcoded credentials | Found | Missed: secrets rules did not match a password inside a connection URL | Missed: B105 and B106 look for password variables, not URLs | Both miss credentials inside a DSN; Gitleaks (Step 8) covers this |
| CR-18, CR-19 Audit logging, enumeration | Found | Missed | Missed | Absence of a control |
| CR-20 Host header forwarded | Missed | Found: `request-host-used`, `nginx.conf 12` | Not scanned | The review followed data through the Python code and treated the nginx config as plumbing. Config files need review too |
| Outside this review (Dockerfiles) |  | 2: `missing-user` in the API and worker Dockerfiles; containers run as root | Not scanned (Python only) | Already raised in the intake assessment and fixed in Step 4 |
| Noise |  | 0 with the registry packs. A wider open-source run also flagged `arbitrary-sleep` on the worker's retry back-off (by design) | 16 of 17: 14 x B101 assert in tests, B310 in a test, B311 `random` in the payee stub (not used for security) |  |

**What this shows**: scanners find dangerous patterns; this code's real problems are missing controls and wrong logic, which have no pattern. The tools missed everything the review found, including the XSS as shipped and a password inside a connection string, but Semgrep caught one config issue the review skipped (CR-20). Neither alone is enough. SterlingLine needs both: people for logic, tools for consistency, and custom rules that turn each human finding into an automatic check.

## Tuning

| Tool | Change | Reason | File |
|---|---|---|---|
| Bandit | Skip B101 (assert) in test files only | pytest uses assert by design; 14 of the 17 results | `.bandit.yml` |
| Bandit | Keep B104 and B311 reported for now | B104 sits on the CR-14 line; B311 goes when the payee stub is replaced. Each gets a `# nosec` with a reason only once its finding is fixed |  |
| Semgrep | Add 3 custom rules | Encode CR-01/CR-02, CR-04 and CR-10 so they cannot return unnoticed | `tools/semgrep/sterlingline-rules.yml` |
| Semgrep | Move the dashboard script to `app.js` (Step 3) | The custom `innerHTML` rule is a JavaScript rule, so it only runs on `.js` files; once the script is in `app.js` it applies, and a strict CSP needs the script out of the HTML anyway |  |
| Semgrep | Add `r/html.security.audit.insecure-document-method` to the scan until Step 3 | Covers the inline-script XSS gap until the script moves to `app.js` |  |
| Semgrep | Leave `arbitrary-sleep` on the worker retry | The loop is rewritten for Redis Streams in Step 5; no suppression needed |  |

After tuning, Bandit reports 3 results instead of 17, all on real code, and the custom rules report 5 true positives on the shipped code with no false alarms: 4 routes without authentication and 1 ignored payee check (their own tests: 3 of 3 pass). The `innerHTML` rule starts reporting when the script moves to `app.js` in Step 3.

## Custom rules written from this review

| Rule | From finding | File |
|---|---|---|
| `sterlingline-api-route-without-auth` | CR-01, CR-02 | `tools/semgrep/sterlingline-rules.yml` |
| `sterlingline-innerhtml-from-data` | CR-04 | `tools/semgrep/sterlingline-rules.yml` |
| `sterlingline-payee-check-result-ignored` | CR-10 | `tools/semgrep/sterlingline-rules.yml` |

## Follow-ups

- New findings CR-03, CR-07, CR-10, CR-11, CR-12, CR-14 are logged in Boards under the Phase 1 epic (`code-review-findings.csv`) and fixed in Steps 2 to 5.
- The threat model is updated for them in the Step 9 re-review.

## Secure PR review checklist

Used on every Phase 1 fix PR before merging; review comments are left on the PR.

- [ ] Every new or changed `/api/v1` route depends on the token check, and checks that the caller owns the object it touches
- [ ] All input is validated against an allow list with a maximum length; unknown fields are rejected
- [ ] Data shown in the browser uses `textContent`; no `innerHTML`, `eval` or inline script
- [ ] Money is integer pence; amounts are bounded; a retry or replay cannot pay twice
- [ ] Changes that must happen together are atomic (one transaction, or an outbox), with locks taken in a fixed order
- [ ] Return values of security checks are used, not ignored
- [ ] Errors returned to callers reveal no internals and nothing about other merchants' accounts
- [ ] Security events are logged with who, what and when, and no personal data
- [ ] No secret, password, key or token in code, config, tests or the commit
- [ ] New dependencies are pinned and locked by hash, and pass pip-audit
- [ ] Blocking calls have timeouts; connections are pooled
- [ ] Tests prove the fix, including the attack it stops
- [ ] The commit is signed and names its work item (AB#)

## Change log

| Date | Change | By |
|---|---|---|
| 27/12/2026 | First version | OO |
