# Incident 2 replay: publicly readable KYC storage (AB#21)

**Requirement:** SR-28. **Threats:** T04 (STRIDE), P07 (LINDDUN). **Environment:** dev, dummy files only.

## What the client had
`storage-bucket` v1.0.0 rebuilt the original configuration on purpose:
- container access level `blob`, so anyone with a file's URL could read it without signing in
- account keys and SAS enabled, so one leaked key gave full access
- public network access, Microsoft-managed keys, no versioning, no soft delete, no retention rule, no access logs

Checkov on v1.0.0: 5 passed, 12 failed. Evidence: `docs/evidence/phase-1/36-kyc-public-read.png`,
`37-checkov-insecure-bucket.png`.

## What changed in v2.0.0
| Control | Setting |
|---|---|
| No anonymous access | `allow_nested_items_to_be_public = false`, container `private` |
| No shared secrets | `shared_access_key_enabled = false`, `default_to_oauth_authentication = true`, SAS expiry 1 hour as a backstop |
| Private network only | `public_network_access = "Disabled"`, network rules Deny, private endpoint in `snet-private-endpoints` with the `privatelink.blob.core.windows.net` zone (dev runs it only when needed, `kyc_private_endpoint_enabled`) |
| Customer-managed key | RSA 3072 key in the environment Key Vault (RSA-HSM outside dev), rotated yearly, reached through a dedicated identity with "Key Vault Crypto Service Encryption User" on that key only |
| Recovery | versioning, 30-day soft delete for blobs and containers, GRS, CanNotDelete lock outside dev |
| Retention | cool after 30 days, archive after 180, delete after 2190 (MLR 2017 reg 40: 5 years after the relationship ends) |
| Accountability | every blob read, write and delete logged to Log Analytics |

The fix updated the existing account in place (no replacement), so stored documents were kept.

Checkov on v2.0.0: 16 passed, 0 failed, 4 skipped with reasons (`infra/README.md`). Evidence:
`38-checkov-secure-bucket.png`, `39-kyc-public-read-refused.png`, `40-kyc-bucket-settings.png`.

## Still to do
- Conftest policy gate in the pull request (step 8), so a change that weakens these settings cannot merge.
- Azure Policy deny assignment for public blob access at subscription level.
- Daily drift detection (SR-18).
