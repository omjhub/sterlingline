# Threat model re-review: end of Phase 1

| | |
|---|---|
| Date | 2027-01-02 |
| Owner | Omajuwa Okotie (OO) |
| Baseline | `stride.md` (v1.0.0, as received), kept unchanged as the record of where the engagement started |
| Diagrams | v1.0.0: `dfd-level-0.png`, `dfd-level-1.png`. After Phase 1: `dfd-level-1-phase-1.png` (same model, `sterlingline.json`) |
| Status | Author review; human review outstanding (R07) |

## What changed in the system

| Change | Step | Effect on the model |
|---|---|---|
| Keycloak added as the identity provider; every `/api/v1` route needs a token and checks account ownership | 2 | New process and data store (realm, client secrets); new trust boundary between merchant and API; new threat T34 |
| nginx TLS edge in front of web, api and Keycloak; port 8000 closed; unknown hosts rejected | 6 | The plain-HTTP flows to api (:8000) and web (:8080) are gone; one HTTPS flow crosses the internet boundary |
| Containers non-root, read-only, no capabilities; images pinned by digest | 4 | Lowers T13 and T07 |
| Secrets generated outside Git; least-privilege database roles; Redis ACL users | 4 | Lowers T19, T20, T18 |
| Redis Streams with acknowledgement, reclaim, dead-letter; sorted locks; reconciliation; velocity limits | 5 | Lowers T11, T24, T27 |
| Azure estate in Terraform with per-environment state in Azure Blob | 7 | New data store (state) and trust boundary (Azure); new threat T35 |
| KYC storage private, customer-managed key, private endpoint | 7 | Lowers T04 |
| Infrastructure pipeline with policy gates, workload identity federation, approval on apply, nightly drift check | 8 | T06 moves from "not built" to built and treated; new threats T36, T37 |
| slsec (own checks) in the infrastructure gate and a nightly role review | 9 | Second engine on T04; ongoing check of standing privileged roles |

## v1.0.0 threats after Phase 1

Residual score is likelihood x impact after the Phase 1 controls. Impact is unchanged unless a control limits the harm itself.

| ID | Threat (short) | Was | Now | Status | Evidence | Still to do |
|---|---|---|---|---|---|---|
| T01 | Anyone moves money from any account | 25 | 1 x 5 = 5 | Treated | 05 to 08 | Authorisation tests in CI (Phase 2) |
| T07 | Hijacked dependency or base image | 25 | 3 x 5 = 15 | Reduced | 16, 17, 42 | SBOM, signing, Kyverno verify (Phase 2) |
| T02 | Wallet tokens read by a proxy (Level 0) | 20 | 20 | Open | | Phase 3 (pinning, HSTS on the wallet API) |
| T03 | Unreviewed manual release | 20 | 2 x 5 = 10 | Reduced | 45 to 49 | GitOps for application releases (Phase 3) |
| T04 | KYC documents publicly readable | 20 | 1 x 5 = 5 | Treated | 36 to 40, 48 to 52, 55 | Azure Policy deny at subscription level |
| T15 | Every merchant's data readable by anyone | 20 | 1 x 4 = 4 | Treated | 05, 07, 08 | |
| T16 | Replayed transfer pays twice | 20 | 1 x 5 = 5 | Treated | 13 | |
| T19 | Database password in the repository | 20 | 1 x 5 = 5 | Treated | 19, 20 | Secrets manager (Phase 3) |
| T05 | Stored XSS in the dashboard | 16 | 1 x 4 = 4 | Treated | 10, 11, 53 | |
| T27 | Payment split under the single limit | 16 | 2 x 4 = 8 | Treated | 26 | Tune limits on real data |
| T08 | Bad fraud rule blocks genuine payments | 15 | 15 | Open | | Phase 5 (flags, canary) |
| T09 | Plain-text traffic inside the network | 15 | 15 | Open | | Phase 3 (mTLS) |
| T13 | Containers run as root | 15 | 2 x 5 = 10 | Reduced | 18 | Minimal images, Falco (Phase 2 and 4) |
| T20 | Superuser changes balances with no audit | 15 | 2 x 5 = 10 | Reduced | 21, 25 | Database audit logging (Phase 4) |
| T22 | Dashboard over plain HTTP | 15 | 1 x 5 = 5 | Treated | 27 to 29 | |
| T29 | Ledger lost with no backups | 15 | 15 | Open | | Phase 4 (replica, backups, restores) |
| T10 | Transfer flood exhausts API and queue | 12 | 12 | Open | | Phase 3 and 4 (rate limits, back-pressure) |
| T11 | Transfer lost when the worker stops | 12 | 1 x 4 = 4 | Treated | 23 | |
| T18 | Redis has no authentication | 12 | 2 x 4 = 8 | Reduced | 22 | TLS to Redis (Phase 3) |
| T23 | Merchant denies sending a transfer | 12 | 2 x 4 = 8 | Reduced | 05 | Security event log (Phase 4) |
| T25 | Unbounded text fields slow the dashboard | 12 | 1 x 4 = 4 | Treated | 12 | |
| T26 | Published Starlette advisory | 12 | 1 x 4 = 4 | Treated | 16, 17 | |
| T24 | Two workers deadlock and lose a transfer | 10 | 1 x 5 = 5 | Treated | 24 | |
| T12 | /readyz leaks internal details | 9 | 1 x 3 = 3 | Treated | 14, 15 | |
| T21 | No security headers | 9 | 1 x 3 = 3 | Treated | 11, 27 | ZAP baseline in CI |
| T17 | Oversized amount gives 500 | 8 | 1 x 2 = 2 | Treated | 12 | |
| T28 | Forwarded headers spoofed through nginx | 6 | 1 x 3 = 3 | Reduced | 30 | CSRF tokens once cookie sessions exist |

## Threats that were "not built yet"

| ID | Threat | Was | Now | Status |
|---|---|---|---|---|
| T06 | CI credentials used to deploy anything | 16 | 2 x 4 = 8 | Built in Step 8 and treated: no pipeline secret (workload identity federation), read-only plan identities, apply identity limited to one resource group, main branch only, approval on every apply (evidence 43, 44, 46). Residual: the agent is long-lived, not ephemeral |
| T32 | Build agent with passwordless sudo | 8 | 8 | Open, carried to Phase 2 (R14) |
| T33 | Issuing CA key on the laptop | 10 | 10 | Open until Phase 3 (R15) |
| T14, T30, T31 | Signing key, AI copilot, KYC upload | | | Not built yet; unchanged |

## New threats from Phase 1 components

| ID | Element | STRIDE | Threat | L | I | Score | Control | Requirement |
|---|---|---|---|---|---|---|---|---|
| T34 | Keycloak | Spoofing, Elevation of privilege | The Keycloak admin console or a leaked client secret lets an attacker mint tokens for any merchant | 2 | 5 | 10 | Admin paths not proxied (404 at the edge), client secrets generated outside Git, realm as code; move secrets to OpenBao in Phase 3 | SR-01, SR-07 |
| T35 | Terraform state (Azure Blob) | Tampering, Information disclosure | State is read or altered, so Terraform's view of the estate is changed or resource details leak | 1 | 5 | 5 | Entra ID only, firewall, versioning and soft delete, delete lock, each pipeline identity limited to its own state blob by an ABAC condition | SR-18 |
| T36 | Policy gate (`policy/`, `tools/slsec/`, exceptions files) | Tampering | An author weakens a policy or adds an exception in the same pull request as the change it lets through, and with one engineer nobody else reviews it | 2 | 4 | 8 | Policy tests must pass, the change is visible in the pull request, exceptions carry a reason and review date; a second reviewer closes it (R07) | SR-16 |
| T37 | State and Key Vault firewalls | Spoofing | Both firewalls trust the lab's home IP, so any device on that network passes the network check | 1 | 4 | 4 | Network check is only the first layer: every request still needs an Entra ID identity with a role; private endpoints replace the allow list when the agent moves into Azure | SR-08 |

## Highest threats after Phase 1

| ID | Threat | Score |
|---|---|---|
| T02 | Wallet tokens read by a proxy | 20 |
| T07 | Hijacked dependency or base image | 15 |
| T08 | Bad fraud rule blocks genuine payments | 15 |
| T09 | Plain-text traffic inside the network | 15 |
| T29 | Ledger lost with no backups | 15 |

Phase 1 brought every v1.0.0 threat it owned that scored 20 or more down to 10 or below, most of them to 5. T07 stays at 15 until its Phase 2 controls (SBOM, signing, admission control) land. What is left at the top is the planned work of Phases 2 to 5.
