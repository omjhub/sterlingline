# Phase 0 hostile review: Gemini's answer

| | |
|---|---|
| Date | 26/12/2026 |
| Reviewer | Gemini (Google AI Studio), prompted with `phase-0-review-prompt.md` |
| Input | requirements.md, abuse-cases.md, threat-model/stride.md, threat-model/linddun.md, dpia-kyc.md, risk-register.md, threat-model/dfd-level-1.png |
| Responses | Every point (R1 to R38) is answered in `phase-0-review.md` |

This is the reviewer's answer exactly as given, kept unedited as evidence. It refers to document versions before the review changes; IDs and scores it quotes may since have changed.

---

1. Missing from the diagram or threat model
R1 — dfd-level-1.png (Trust boundaries: SterlingLine host (Docker network) vs Data tier)
What is wrong: PostgreSQL and Redis are drawn inside a separate Data tier trust boundary outside SterlingLine host (Docker network). Yet stride.md ("Out of scope, with reasons") states that their ports are not published in docker-compose.yml and "T18 and T20 assume an attacker already on the host or the Docker network." In v1.0.0 they run on the same host and Docker network, so the diagram invents a network trust boundary that does not exist.
What to change: Move PostgreSQL and Redis inside the SterlingLine host (Docker network) boundary (or add an explicit note showing there is no network segmentation between app and data containers in v1.0.0), and model a real network boundary only once Kubernetes network policies / private subnets exist.
R2 — dfd-level-1.png (Missing return flows and mislabelled crossings: API client -> api, api <-> Redis, api <-> PostgreSQL, Config -> worker -> api)
What is wrong:
API client -> api (FastAPI) is one-way; there is no response flow back to the client, hiding the disclosure vectors in T12 (/readyz errors), T15 (GET /api/v1/accounts and GET /api/v1/transfers), P05 (FAILED reason enumeration), and P06.
api (FastAPI) -> PostgreSQL is one-way and labelled "Insert transfer, read accounts (SQL)", omitting GET /api/v1/transfers reads, /readyz queries, and the return data flow.
The crossed double-headed arrows between api/Redis and worker/PostgreSQL share a single label "Lock, debit, credit, set status", making it appear that api performs row locks and debits against Redis, while leaving api -> Redis (enqueue transfer ID) unlabelled.
The "DB password" arrow from Config passes through worker on its way to api, implying worker supplies credentials to api, and Config omits Redis config and web (nginx.conf).
What to change: Draw separate, explicitly labelled bidirectional flows for API client <-> api, api <-> PostgreSQL, api -> Redis (Enqueue transfer ID), and worker <-> PostgreSQL (Lock, debit, credit, set status). Split Config arrows so api and worker read Config independently.
R3 — dfd-level-1.png (Missing actors, data stores, and flows: logs, upstream build sources, host-level DB/Redis access)
What is wrong:
There is no log sink / stdout data store or flow, even though P01, DR-03, SR-05, and SR-06 depend on what api and worker write to logs.
There is no external entity or flow for upstream package/image registries (PyPI, Docker Hub/base images, Git repo) feeding Docker host (compose), even though T07 is scored 25 on Docker host (compose).
There is no flow from Engineer / Docker host (compose) to PostgreSQL, Redis, or Config (and no Fraud rules store/config in worker despite T08).
What to change: Add a Logs data store receiving flows from web, api, and worker; add upstream code/package/image registries feeding Docker host (compose); and add an administrative flow from Docker host (compose) to Config, PostgreSQL, and Redis.
R4 — stride.md (Missing threat class: fraud structuring / velocity bypass from AC-12)
What is wrong: abuse-cases.md identifies AC-12 (splitting a large payment into many transfers just under the single-transfer limit), which works today (Works), yet stride.md contains no threat for fraud rule bypass or payment structuring.
What to change: Add a STRIDE threat (Tampering / Elevation of privilege or business logic abuse on api and worker) for cumulative velocity / structuring bypass, and link it to a dedicated fraud-velocity requirement and the risk register.
R5 — stride.md (Missing threat class: web (nginx) -> api (FastAPI) proxy threats and browser CSRF)
What is wrong: stride.md claims "STRIDE per element and per flow crossing a trust boundary", yet the web (nginx) -> api (FastAPI) proxy flow has zero threats: no header spoofing (X-Forwarded-For / Host spoofing to bypass rate limits or inject poison links), no path-normalisation mismatch between nginx and FastAPI, and no CSRF threat for browser-initiated state changes once dashboard authentication is introduced.
What to change: Add proxy header-spoofing / path-parsing threats on web -> api and a CSRF threat on Merchant browser -> web -> api.
R6 — stride.md (Missing threat class: backups, ransomware/ledger corruption, and container escape on api and worker)
What is wrong:
requirements.md SR-19 mandates a 2-hour restore for "Make a payment" and risk-register.md tracks R01, yet stride.md has no threat for ledger/database corruption, accidental deletion, ransomware, or missing/untested backups.
T13 covers container break-out only on web (nginx), ignoring api (FastAPI) and worker (even though T26 notes api runs as root and worker holds DB superuser credentials and talks directly to PostgreSQL/Redis).
What to change: Add a Denial of service / Tampering threat for PostgreSQL data loss/corruption without tested backups, and broaden T13 to cover api (FastAPI) and worker.
R7 — stride.md (Missing threat class: AI/LLM prompt injection and KYC insider/tampering threats despite partial future scope)
What is wrong: stride.md includes future/Level 0 items (T02, T04, T08) in the main table, yet completely omits AI prompt injection (AC-09 in abuse-cases.md), PII leakage to LLMs (P02, DR-04), and insider/unauthorised access to KYC documents (P08, DR-02) or malicious KYC file uploads (V5 in requirements.md).
What to change: Either restrict stride.md strictly to v1.0.0 (moving T02, T04, T08 to a Phase 1–5 table) or include the corresponding Phase 1–5 threats for KYC upload/insider access and AI/copilot tool abuse so the threat model is not selectively blind.
2. Threats or risks rated wrongly
R8 — risk-register.md (R07: "Four-eyes review not met while working alone", L=4, I=3, Score=12, Treatment=Accept)
What is wrong: You cannot unilaterally "Accept" breaking a mandatory sponsor bank requirement (SR-16, Sponsor bank req. 1). Moreover, T03 (unreviewed production change) is rated Impact 5 (Score=20) in stride.md, whereas R07 downgrades the same root failure to Impact 3 (Score=12) to push it out of monthly review.
What to change: Raise Impact to 5 (Score 20), change Treatment from Accept to Reduce (or require explicit written Sponsor Bank waiver/time-boxed exception), and enforce a real second-engineer review before any merge to main or production deployment rather than only on "security PRs".
R9 — stride.md (T16: Replay / missing idempotency key, L=4, I=4, Score=16)
What is wrong: Replaying a captured transfer request to pay out twice is direct unauthorised funds movement, identical in financial impact to T01 (Impact 5) and R03 (Impact 5). Rating Impact as 4 understates double-payout loss.
What to change: Raise T16 Impact to 5 (Score 20).
R10 — stride.md (T22: Dashboard served over plain HTTP on :8080, L=3, I=4, Score=12)
What is wrong: An active MitM against plain HTTP on the public internet can inject arbitrary JavaScript into the dashboard response, completely bypassing SR-02 (CSP and textContent), hijacking authenticated merchant sessions, and initiating unauthorised transfers—the same Impact 5 as T01 and T02 (which is L=4, I=5, Score=20).
What to change: Raise T22 to at least L=4, I=5 (Score 20, High).
R11 — stride.md (T24: Worker deadlock + BRPOP losing accepted transfers, L=2, I=4, Score=8)
What is wrong: Discounting Likelihood to 2 ("not possible in v1.0.0, which runs one worker") hides a guaranteed concurrency defect as soon as horizontal scaling (AC-08, T10) is enabled, and silently dropping committed/accepted customer payments is a severe financial and regulatory failure (Impact 5, not 4).
What to change: Rate T24 at L=3–4, I=5 (Score 15–20) for the target multi-worker architecture, or track it explicitly as a Phase 1 release blocker before more than one worker is ever run.
R12 — stride.md (T25: Unbounded reference and account fields, L=3, I=2, Score=6)
What is wrong: Because GET /api/v1/transfers returns all transfers and the dashboard re-renders them every 3 seconds, an attacker can store megabyte-scale strings once and permanently degrade or crash the dashboard and API for every merchant. Stored application-layer DoS against all tenants is not Impact 2.
What to change: Raise T25 Impact to 4 (Score 12, Medium).
R13 — stride.md (T08: Bad fraud rule blocking ~12.5% of genuine payments, L=3, I=4, Score=12)
What is wrong: Blocking 12.5% of merchant payouts across the platform has already occurred (incident 5) and breaches Faster Payments availability and operational resilience tolerances (R01, SR-19).
What to change: Raise T08 Impact to 5 (Score 15, High).
R14 — risk-register.md (R05: "Sponsor bank pauses Faster Payments access", L=3, I=5, Score=15)
What is wrong: On v1.0.0 today, SterlingLine fails nearly all sponsor bank requirements (SR-16 to SR-20, SR-08, SR-23, SR-24) and has already suffered 5 incidents. Assessing Likelihood as 3 (Medium-level probability) is complacent.
What to change: Raise R05 Likelihood to 5 (Score 25) until the Phase 1–3 sponsor bank controls are evidenced, bringing it into monthly executive review.
R15 — risk-register.md (R15: "Issuing CA key stored on the laptop until Phase 3", L=2, I=4, Score=8)
What is wrong: Compromise of an Issuing CA private key allows an attacker to mint trusted mTLS client and server certificates across the entire platform (total collapse of SR-08 internal trust), while the key sits on an endpoint alongside a sudo-enabled build agent (R14).
What to change: Raise R15 Impact to 5 (Score 10) and treat moving the Issuing CA out of a developer laptop into an HSM/Key Vault/OpenBao as a prerequisite before any production or staging mTLS relies on it.
R16 — dpia-kyc.md (DR-08: Third-party KYC provider misuse/over-retention, Residual risk = Low)
What is wrong: Section 8 claims DR-08 drops from Medium to Low solely through an Article 28 processing agreement and a yearly due-diligence review. Paper contracts and annual questionnaires do not technically prevent data over-retention or secondary use by a sub-processor, especially where potential Article 9 biometric face-matching is unresolved.
What to change: Keep DR-08 residual risk at Medium until technical deletion confirmations, sub-processor controls, and the provider's biometric processing method are verified.
3. Requirements not testable as written, or missing
R17 — requirements.md (SR-03: Input validation)
What is wrong: Untestable in two places: "positive with a documented upper bound" names no numeric bound or where it is documented, and SR-03 omits length limits and character allow-lists for free-text fields such as reference (T25). Worse, hardcoding "account IDs match \ACC` plus digits" permits sequential IDs (ACC001), directly conflicting with linddun.md P06 ("Non-guessable account identifiers"`).
What to change: Specify the exact maximum transfer amount (or cite the authoritative config/limit table), mandate explicit length and character-set limits on all string fields (reference, etc.), and require non-sequential/opaque account IDs (e.g. UUIDv4 or ACC + high-entropy random token) if P06 is to be met.
R18 — requirements.md (SR-11: Rate limiting, and missing fraud velocity requirement for AC-12)
What is wrong: "limits documented" is not a testable acceptance criterion without concrete per-client/global thresholds and burst/window definitions. It also covers only "Money-moving calls", leaving GET /api/v1/transfers, GET /api/v1/accounts, and /readyz unthrottled. Finally, abuse-cases.md AC-12 claims "Stopped by: SR-11, a velocity rule in the fraud service", yet SR-11 contains no cumulative monetary velocity rule.
What to change: Define baseline per-client and global rate limits (and include read/health endpoints), and add a new requirement (e.g. SR-27) for cumulative per-merchant/per-account amount and count velocity rules in the fraud service.
R19 — requirements.md (SR-15: Third-party component patching SLA)
What is wrong: "critical 7 days, high 30 days" does not state the severity source (CVSS v3/v4, vendor advisory, KEV), whether OS base image packages (nginx, PostgreSQL, Redis, Debian/Alpine) are in scope alongside Python dependencies, or the required process when no upstream patch exists.
What to change: Specify CVSS severity basis (and immediate escalation for KEV/actively exploited flaws), explicitly include OS/container image layers via Trivy alongside pip-audit, and require documented compensating controls or virtual patching if no vendor fix is available within SLA.
R20 — requirements.md (SR-18: Infrastructure as code and drift, vs dpia-kyc.md DR-01)
What is wrong: dpia-kyc.md maps DR-01 to SR-18 and relies on SR-18 for public-access blocks, Checkov/Conftest PR gates, and customer-managed encryption keys (CMK) in Key Vault. None of those appear in SR-18—a Terraform-deployed public, unencrypted bucket passes SR-18 as written.
What to change: Add explicit controls to SR-18 (or a new storage security requirement) requiring private-by-default object storage, public-access block policies enforced by IaC policy-as-code gates in CI, and encryption at rest with Key Vault CMK.
R21 — requirements.md (SR-19: "Make a payment" can be restored within 2 hours)
What is wrong: Specifies RTO (2 hours) with zero RPO (Recovery Point Objective). For a payment ledger, restoring from a 12-hour-old backup loses settled financial transactions. It also omits backup immutability/isolation and post-restore ledger reconciliation.
What to change: Add an explicit RPO (e.g., RPO = 0 for committed transfers via synchronous/WAL replication), immutable off-site/isolated backups, and mandatory reconciliation before reopening payment traffic.
R22 — requirements.md (SR-21: LLM PII protection, plus missing requirements for P04 and AC-09)
What is wrong: Verified by: Langfuse trace review only detects PII leaks after customer data has already left the platform. More critically, linddun.md P04 (AI transparency notice and mandatory human review of AI-flagged blocks) maps to SR-21, which says nothing about either; and abuse-cases.md AC-09 (indirect prompt injection mitigated by read-only tools and human approval) has no requirement at all.
What to change: Require pre-egress deterministic redaction/blocking tests at the LLM gateway (not just post-hoc Langfuse trace reviews), and add explicit requirements for P04 (customer AI disclosure + human-in-the-loop review) and AC-09 (least-privilege/read-only copilot tools + human approval for state-changing actions).
R23 — requirements.md (SR-24: Canary rollback on fraud rules)
What is wrong: "watches the block rate" has no threshold, baseline window, or maximum rollback time, making it untestable.
What to change: Define quantitative rollback triggers (e.g., block rate exceeds baseline by >X percentage points or absolute >Y% over Z minutes, triggering automatic rollback within N minutes).
R24 — requirements.md (SR-25 and SR-26: KYC retention and access control)
What is wrong:
SR-25 requires automatic deletion "five years after the business relationship ends", yet standard blob storage lifecycle rules run on object age unless driven by an offboarding event/tag, and SR-25 ignores KYC data held in PostgreSQL (dpia-kyc.md Section 2) and at the third-party KYC provider (DR-08).
SR-26 embeds a non-technical policy statement ("used only for anti-money-laundering checks"), omits the review cadence and unusual-volume alerting promised in dpia-kyc.md DR-02, and covers only "KYC documents", omitting KYC screening results stored in PostgreSQL.
What to change: Extend SR-25 to trigger retention timers from relationship-end events across object storage, PostgreSQL, and the KYC provider; extend SR-26 to cover PostgreSQL KYC results, technical network/IAM isolation blocking analytics export, anomalous-volume alerting, and quarterly access reviews.
R25 — requirements.md (Missing requirements for T18, T20, and T24)
What is wrong:
T20 requires "Separate least-privilege DB roles for api and worker, database audit logging, balance reconciliation", but links to SR-06 and SR-07. Neither SR-06 nor SR-07 mandates non-superuser DB roles, separate api/worker DB grants, or balance reconciliation.
T18 requires "Redis AUTH with per-service ACLs, network policy so only api and worker can reach it", but links to SR-07 and SR-08. Neither requires Redis ACLs or Kubernetes/host network segmentation.
T24 requires "Lock accounts in a fixed order (sorted IDs)", but links to SR-12 and SR-13, neither of which specifies deterministic lock ordering.
What to change: Add explicit requirements for least-privilege DB/Redis RBAC and ACLs, network segmentation between web/ingress and data stores, automated ledger balance reconciliation, and deterministic lock ordering (sorted IDs).
4. What I would attack first tomorrow, and which document fails to stop it
R26 — Immediate attack path on v1.0.0 tomorrow: Unauthenticated API harvest + XSS/Starlette/DoS pivot to DB superuser & Redis (:8000 & :8080)
How I would attack tomorrow:
Immediate fund theft & full data harvest: Call GET /api/v1/accounts and GET /api/v1/transfers on exposed port :8000 (T15, AC-10) to pull every merchant's account ID and balance, then call POST /api/v1/transfers (T01, AC-01) to drain accounts—or replay transfers (T16, AC-03) and split payments below any future per-transfer limit (AC-12).
Same-day pivot into the internal network: Send a known Starlette exploit (T26, AC-15) against :8000 (or plant stored XSS in a transfer reference via T05 to hijack an operator/merchant browser, or DoS every dashboard via an unbounded reference string per T25). Once code execution or SSRF is achieved inside api (running as root), read the environment/code defaults (T19) to grab the PostgreSQL superuser password (T20) and connect directly to unauthenticated Redis (T18) on the shared Docker network—modifying balances directly with no audit trail or altering queued transfers.
Even after Phase 1 goes live: Sniff or MitM plain HTTP on :8080/:8000 (T22) to steal newly added OAuth tokens or inject JS into the dashboard, because TLS (SR-08) and secrets management (SR-07) are deferred until Phase 3.
Which documents fail to stop it:
stride.md ("Out of scope, with reasons") dismisses direct PostgreSQL/Redis access because ports aren't published on the host—ignoring that api is exposed on :8000 with 7 known Starlette CVEs (T26), runs as root, and shares the Docker network with unauthenticated Redis and superuser PostgreSQL.
requirements.md fails to stop the follow-on attacks even when implemented: (a) it schedules SR-07 (secrets/rotation) and SR-08 (TLS/mTLS) for Phase 3 while putting SR-01/SR-09 (auth) and SR-18 (KYC storage) in Phase 1; (b) SR-03 omits length limits on reference (T25); (c) no requirement exists for fraud velocity limits (AC-12), DB least-privilege roles (T20), or network segmentation (T18, T20); and (d) SR-23 (non-root containers) is delayed until Phase 2.
risk-register.md (R07) accepts unreviewed solo changes, leaving T03 / AC-07 open during rapid Phase 1–2 remediation.
5. Factually wrong or legally/technically flawed statements
R27 — dpia-kyc.md (Header & Section 9: Self-serving DPO review and premature waiver of ICO prior consultation)
What is wrong: dpia-kyc.md designates "OO, acting as Data Protection Officer"—the same DevSecOps lead authoring the DPIA and building the system—and then signs off in Section 9 claiming "No high residual risk remains, so prior consultation with the ICO is not needed" even though: (a) none of the controls are built yet, (b) it has not yet been confirmed with legal whether UK GDPR Article 9 special-category biometric face matching is used (Section 5), and (c) DR-08 relies only on a contract. Under UK GDPR Article 38(6), a DPO cannot hold a role that creates a conflict of interest (such as determining the purposes/means or self-approving engineering controls), and under Article 36(1), prior consultation cannot be waived on unbuilt controls and unresolved Article 9 processing.
What to change: Remove OO as acting DPO, obtain independent DPO/legal sign-off before Phase 1 KYC go-live, and explicitly record that Article 36 prior consultation remains conditional until biometric method and technical controls are verified.
R28 — dpia-kyc.md (Section 3 & Section 5: Missing UK GDPR Article 10 lawful basis and misclassified PEP data)
What is wrong: Section 3 states "Sanctions and politically exposed person screening can return criminal offence data (Article 10)". First, PEP status itself is not criminal offence data under UK GDPR Article 10 (though sanctions/adverse media screening can return criminal offence data). Second—and critically—Section 5 sets out an Article 6 basis and an Article 9(2)(g) basis for biometrics, but completely omits the mandatory UK GDPR Article 10 / Data Protection Act 2018 Section 10(5) & Schedule 1 condition required to process criminal offence data, even for pass/refer/fail results derived from criminal screening. Also, citing DPA 2018 Schedule 1 "preventing fraud" (Para 14) for general KYC onboarding is questionable because Para 14 is restricted to disclosures/arrangements with anti-fraud organisations; Para 10 (preventing/detecting unlawful acts) or Para 12 (regulatory requirements) are the standard AML conditions to check with legal.
What to change: Clarify that PEP status is not Article 10 data, add an explicit DPA 2018 Schedule 1 basis for Article 10 screening data in Section 5, and have legal confirm the exact Schedule 1 paragraphs (e.g. Para 10/12 vs 14).
R29 — dpia-kyc.md & linddun.md (Section 3/5, P09: Incomplete statements of Money Laundering Regulations 2017 Reg 40 & Reg 41)
What is wrong: dpia-kyc.md Section 3 reduces MLR 2017 Regulation 40 to "five years after the business relationship ends, and personal data to be deleted after that period unless another law requires it to be kept", omitting the trigger for occasional transactions (5 years from transaction completion), the Reg 40(5) exceptions for court proceedings and data-subject consent, and the 10-year upper limit in Reg 40(4). Similarly, Reg 41 (dpia-kyc.md Section 5, P09) permits secondary processing where permitted by another enactment or with data-subject consent (Reg 41(3)).
What to change: State the full Regulation 40(3)–(5) retention triggers/exceptions (including occasional transactions) and note that while SterlingLine adopts strict AML-only use as policy, Regulation 41 contains statutory/consent exceptions.
R30 — requirements.md (SR-01, SR-09 vs T05, T22, and Out of scope: OAuth 2.1 client credentials architectural flaw)
What is wrong: T01 and requirements.md ("Out of scope") state that merchants use OAuth 2.1 client credentials (SR-09), and there is "no password login" or browser sign-in yet. Yet stride.md T05 claims stored XSS in the dashboard "can steal their sessions", and dfd-level-1.png shows Merchant browser submitting the "Dashboard and transfer form" via web (nginx) -> api. OAuth 2.1 client_credentials is strictly for confidential server-to-server clients—it cannot be used safely from a browser SPA without exposing the client secret, and if there are no browser sessions in v1.0.0, T05 cannot steal sessions today.
What to change: Clarify the authentication split between machine-to-machine API clients (OAuth 2.1 client_credentials) and the browser dashboard (Authorization Code + PKCE via Keycloak, bringing ASVS V6/V7 into scope when dashboard auth is added in Phase 1, or removing the browser transfer form if the dashboard is strictly API-only).
R31 — stride.md (T13: Container root claim)
What is wrong: T13 states "A flaw in a container running as root on a full base image gives an attacker root on the host". Running as UID 0 inside a container gives root inside the container's user/mount namespaces; it does not automatically give root on the host unless combined with a container escape (kernel flaw, privileged container, host mounts, or dangerous capabilities).
What to change: Reword T13 accurately: running as root with a full base image and default capabilities eases post-exploitation and increases the risk and blast radius of a container escape onto the host.
R32 — requirements.md (SR-02: Conflating textContent with universal context encoding; SR-19: FCA SYSC 15A)
What is wrong:
SR-02 states "output-encoded for its context (\textContent`, never `innerHTML`)". textContent is a safe DOM text sink, not context-aware output encoding for URLs (href`), CSS, or JS contexts.
SR-19 reduces FCA SYSC 15A to "\"Make a payment\" can be restored within 2 hours". SYSC 15A requires board-approved impact tolerances across mapped end-to-end dependencies (people, processes, technology, third parties including the sponsor bank) tested against severe but plausible scenarios—not a single IT restore drill.
(Verification note) Specific OWASP ASVS 5.0.0 requirement sub-numbers in requirements.md (e.g. 10.4.11, 15.4.2, 16.5.3) should be checked directly against the published OWASP ASVS 5.0.0 (May 2025) text, as several chapters were renumbered in 5.0.0; I cannot confirm every sub-clause number from memory without the spec text.
What to change: Expand SR-02 to require context-appropriate encoding/URL allow-listing beyond textContent; expand SR-19 to reference dependency mapping and severe-but-plausible scenario testing under SYSC 15A; and verify all cited v5.0.0-* IDs against the ASVS 5.0.0 standard document.
6. Inconsistencies between documents
R33 — risk-register.md vs stride.md and dpia-kyc.md (Risk scores contradict linked threat/DPIA scores)
What is wrong:
R02 (Score=20, L=4, I=5) links T07, which is scored 25 (L=5, I=5) in stride.md.
R04 (Score=15, L=3, I=5) links T04 (scored 20, L=4, I=5 in stride.md) and DR-01 (rated Probable / Severe / High in dpia-kyc.md).
R07 (Score=12, L=4, I=3) links T03, which is scored 20 (L=4, I=5) in stride.md.
What to change: Align risk scores with the highest linked threat/DPIA score (or explicitly document why residual/business likelihood or impact differs) so R02, R04, and R07 receive the right review cadence.
R34 — stride.md (T19 vs "Out of scope, with reasons")
What is wrong: T19 states "The database password is in the repository and repeated as code defaults, so anyone with the code can reach the database" (L=4, I=5, Score=20), whereas "Out of scope, with reasons" states PostgreSQL ports are not published in docker-compose.yml so direct external access is impossible without already being on the host or Docker network.
What to change: Clarify T19 to state the precondition (an attacker who obtains the password from the repo can use it once on the host/network, via SSRF/RCE, or if the port/DB is later exposed) and ensure T19/T20 ratings are consistent.
R35 — stride.md ("AI review record" & origin) vs stride.md table vs linddun.md
What is wrong:
stride.md "AI review record" claims Claude proposed "23 threats, 7 privacy threats" and "Added: 23 + 7 kept after review". Yet the "Origin" paragraph states only 9 STRIDE threats (T15 to T23) were drafted with Claude (T01 to T14 came from the plan starter), and linddun.md contains 9 privacy threats (P01 to P09), not 7.
linddun.md header says "AI-drafted (Claude), reviewed by OO", even though P05 and P06 say "analyst review" and P08 and P09 cite "DPIA (DR-02)" and "DPIA (DR-06)".
What to change: Reconcile the exact counts and sources in the AI review record and linddun.md header so the audit trail is accurate.
R36 — abuse-cases.md (Unreviewed status) vs stride.md & linddun.md (Downstream dependencies)
What is wrong: abuse-cases.md still reads "Review status: AI-drafted, to be reviewed by OO. Change this line to 'AI-drafted, reviewed by OO' only after checking every row yourself." Yet stride.md (T15, T16, T17, T19) and linddun.md (P01) already treat AC-03, AC-10, AC-11, and AC-14 as reviewed sources.
What to change: Complete and sign off the row-by-row review of AC-10 to AC-17 in abuse-cases.md (and fix AC-12 / AC-10 mappings) before relying on them in Phase 0 sign-off.
R37 — requirements.md vs dpia-kyc.md (Phase sequencing contradiction for KYC launch)
What is wrong: dpia-kyc.md Section 9 approves Phase 1 KYC build on condition that measures including SR-08 (TLS 1.2+), SR-18, SR-25, and SR-26 protect real documents, and requirements.md places SR-18, SR-25, and SR-26 in Phase 1. However, requirements.md schedules SR-07 (secrets manager / no hardcoded secrets) and SR-08 (TLS 1.2+ / mTLS) for Phase 3, meaning Phase 1 KYC and OAuth APIs would run without TLS or secrets management if delivered strictly by phase labels.
What to change: Pull external/provider TLS (SR-08 north-south & egress) and secrets management (SR-07) into Phase 1 as prerequisites for storing or transmitting any real KYC data or OAuth credentials, keeping internal mesh mTLS in Phase 3 if needed.
R38 — Cross-document broken links (risk-register.md, linddun.md, dpia-kyc.md, requirements.md)
What is wrong:
risk-register.md R04 links P03 (retention) but omits SR-25 in How it is treated; R10 links T18 and T20 but omits SR-08 and SR-06; R11 links P05 (error enumeration) but omits SR-05; R05 states SR-16 to SR-20 for sponsor bank compliance, omitting SR-08, SR-23, and SR-24 (all tagged with sponsor bank requirements in requirements.md).
risk-register.md R14 ("none (Phase 0 guide 8.5)") and R15 ("ADR-0002") are delivery/key-management threats missing from stride.md's "Threats to the delivery platform" section.
dpia-kyc.md Section 2 stores KYC check results in PostgreSQL, while SR-26 only restricts access to "KYC documents", leaving PostgreSQL KYC records uncovered.
requirements.md Addresses column omits dozens of Phase 0 threats and abuse cases added later (e.g. T15–T26, AC-03, AC-10–AC-17, P05–P07), breaking bidirectional traceability.
What to change: Update the How it is treated and Addresses columns across risk-register.md and requirements.md to restore complete bidirectional traceability, add R14/R15 to stride.md's delivery-platform table, and extend SR-26 to PostgreSQL KYC results.
