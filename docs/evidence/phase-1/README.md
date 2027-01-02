# Phase 1 evidence

One file per claim, numbered in the order the work was done. Each caption says what the
file proves. The Phase 1 exit check (`../../phase-1-exit-check.md`) points here by number.
Check that every file has a caption and every caption a file: `scripts/check-evidence.sh`.

## Step 1: code review and scanners

| File | What it proves |
|---|---|
| `01-transfer-data-flow.png` | Data flow of a transfer through v1.0.0, drawn for the manual code review |
| `02-custom-rules.png` | The two custom Semgrep rules finding what the registry packs missed |
| `03-boards-epic.png` | Phase 1 epic AB#34 with every finding as a child work item |
| `04-review-pr-merged.png` | The code review report merged through a signed, checked pull request |
| `semgrep-v1.json` | Semgrep registry packs on v1.0.0 (raw output) |
| `semgrep-custom-v1.json` | Custom SterlingLine Semgrep rules on v1.0.0 (raw output) |
| `bandit-v1.json` | Bandit defaults on v1.0.0 (raw output) |
| `bandit-v1-tuned.json` | Bandit with the tuned configuration (raw output) |

## Step 2: authentication and authorisation (F01)

| File | What it proves |
|---|---|
| `05-f01-smoke.png` | No token gives 401, another merchant's account gives 403, own account succeeds |
| `06-keycloak-signin.png` | The dashboard signs in through Keycloak |
| `07-dashboard-own-account.png` | A signed-in merchant sees only their own accounts |
| `08-dashboard-403.png` | A request for another merchant's account is refused with 403 |

## Step 3: input, output and errors (F02, F11, F12, CR-09)

| File | What it proves |
|---|---|
| `10-f02-payload-as-text.png` | The stored XSS payload renders as plain text |
| `11-f02-csp-header.png` | The Content-Security-Policy header is set on the dashboard |
| `12-f12-422-oversized.png` | An oversized amount gives 422, not a 500 |
| `13-cr09-idempotency.png` | A replayed transfer with the same idempotency key pays out once |
| `14-f11-readyz-before.png` | Before: /readyz leaked internal error details |
| `15-f11-readyz-after.png` | After: /readyz returns a generic 503 body |

## Step 4: dependencies, containers, secrets and least privilege (F03 to F06, AB#27)

| File | What it proves |
|---|---|
| `16-f03-pip-audit-before.png` | Before: pip-audit lists the known Starlette vulnerabilities |
| `17-f03-pip-audit-after.png` | After: pip-audit on the new locked images reports no known vulnerabilities |
| `18-f05-non-root.png` | Every container runs as a non-root user with a read-only filesystem |
| `19-f06-gitleaks-history.png` | Gitleaks over the whole history: the old password found, then allow-listed as rotated |
| `20-f06-old-password-dead.png` | The old database password no longer works |
| `rotate-secret.png` | The secret rotation script replacing a generated secret |
| `21-ab27-drop-table-denied.png` | The api database role cannot drop tables (least privilege) |
| `22-ab27-redis-noauth.png` | Redis refuses commands without an ACL user |

## Step 5: reliable transfers (F10, T24, SR-13, AB#20)

| File | What it proves |
|---|---|
| `23-f10-crash-recovery.png` | A worker killed mid-transfer loses nothing: the message is reclaimed and completed |
| `24-t24-no-deadlock.png` | Two workers processing opposite transfers do not deadlock |
| `25-sr13-reconciled.png` | Balances reconcile against opening balances and transfers |
| `26-ab20-velocity-blocked.png` | Transfers over the velocity limit are blocked |

## Step 6: TLS edge (F07, CR-20)

| File | What it proves |
|---|---|
| `27-f07-padlock-chain.png` | HTTPS with a certificate chain from the SterlingLine CA |
| `28-f07-port-8000-closed.png` | The API's port 8000 is no longer reachable from the host |
| `29-f07-testssl.png` | testssl.sh summary: TLS 1.2 and 1.3 only, no known weaknesses |
| `29-f07-testssl.html` | Full testssl.sh report |
| `30-cr20-forged-host.png` | A request with a forged Host header is rejected |

## Step 7: Azure, Terraform and the KYC bucket (incident 2, AB#21)

| File | What it proves |
|---|---|
| `31-azure-budget.png` | The £20 monthly budget with alerts, managed in Terraform |
| `32-import-drill-no-changes.png` | A hand-made resource group imported into Terraform; plan shows no changes |
| `33-state-account-settings.png` | State accounts: Entra only, versioned, soft delete, firewall, delete lock |
| `34-dev-applied.png` | Dev environment applied from Terraform |
| `35-prod-plan-only.png` | Prod planned, not applied |
| `35b-staging-plan-only.png` | Staging planned, not applied |
| `35c-dr-plan-only.png` | DR planned, not applied |
| `36-kyc-public-read.png` | Before: a dummy KYC file read anonymously from the client's bucket |
| `37-checkov-insecure-bucket.png` | Before: Checkov, 5 passed and 12 failed on the insecure bucket module |
| `38-checkov-secure-bucket.png` | After: Checkov passes on storage-bucket v2.0.0 |
| `39-kyc-public-read-refused.png` | After: the same anonymous request is refused with 403 |
| `40-kyc-bucket-settings.png` | After: anonymous access, account keys and public network off; customer-managed key; private endpoint |

## Step 8: infrastructure pipeline, policy gates and drift (SR-18, SR-28, AB#23)

| File | What it proves |
|---|---|
| `41-opa-test-passing.png` | The Rego policies' unit tests pass |
| `42-ci-secrets-and-sast.png` | Gitleaks and the custom Semgrep rules run on every pull request |
| `43-service-connections.png` | Five service connections using workload identity federation, no secret |
| `44-apply-identity-roles.png` | The dev apply identity's roles: scoped, some with ABAC conditions |
| `45-infra-plan-summary.png` | The dev plan shown to the reviewer in the run summary |
| `46-dev-apply-approval.png` | The dev apply waiting for approval on the sterlingline-dev environment |
| `47-dev-applied-by-pipeline.png` | Dev applied by the pipeline from the approved plan |
| `48-conftest-blocks-public-bucket.png` | Conftest SL-001 blocks a pull request that makes the KYC container public |
| `49-github-merge-blocked.png` | GitHub refuses to merge that pull request (required check failed) |
| `50-checkov-tflint-results.png` | TFLint passes and Checkov fails on the same pull request |
| `51-drift-run-failed.png` | The nightly drift check fails on a hand-added tag |
| `52-drift-work-item.png` | The drift check opened an Azure Boards issue automatically |
| `53-semgrep-unauth-route.png` | The custom Semgrep rule flags API routes with no authentication |

## Step 9: slsec and the Risk form (AB#3)

| File | What it proves |
|---|---|
| `54-slsec-tests-coverage.png` | slsec: 33 tests pass, coverage above the 90% gate |
| `55-slsec-iac-check.png` | slsec iac-check on the real dev plan: no findings |
| `55b-slsec-iac-check.png` | slsec iac-check on the same plan with the KYC container public: SLS-003 |
| `56-slsec-azure-rbac.png` | slsec azure-rbac: a powerful role held by a person found, then recorded as a dated exception |
| `57-risk-form.png` | The Risk work item form shows its assessment fields |
