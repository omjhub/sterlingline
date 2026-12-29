# Module: storage-bucket

**Version:** 2.0.0 (git tag `infra/modules/storage-bucket/v2.0.0`). v1.0.0 was the client's
insecure original, rebuilt on purpose for incident 2 (AB#21); this version is the fix.

A private blob container for sensitive documents (KYC), meeting SR-28.

## Security defaults (fixed by the module)
- No anonymous access at any level; public network access disabled; private endpoint only.
- Account keys and SAS disabled (Entra ID only); SAS expiry policy of 1 hour as a backstop.
- Customer-managed key in Key Vault, reached through a dedicated identity that may only
  wrap and unwrap that one key; the key rotates every year.
- Versioning and 30-day soft delete for blobs and containers.
- Lifecycle: cool after 30 days, archive after 180, delete after `delete_after_days`
  (at least 5 years, MLR 2017 reg 40); old versions and snapshots after 90 days.
- Every blob read, write and delete logged to Log Analytics.
- CanNotDelete lock on the account (`delete_lock_enabled`, default `true`).
- Accepted Checkov findings: CKV_AZURE_33 (no queues), CKV2_AZURE_21 (logging is by
  diagnostic setting), CKV_AZURE_112 (dev uses a software key to save cost).

## Inputs
`name`, `resource_group_name`, `location`, `container_name`, `key_vault_id`,
`log_analytics_workspace_id`, `private_endpoint_subnet_id`, `private_dns_zone_id`,
`key_type` (default `RSA-HSM`), `private_endpoint_enabled` (default `true`),
`delete_after_days` (default `2190`), `delete_lock_enabled` (default `true`), `tags`.

## Outputs
`id`, `name`, `container_name`, `blob_endpoint`, `key_id`
