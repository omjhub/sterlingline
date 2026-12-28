# ADR-0003: Terraform state layout and the dev-only apply decision

| | |
|---|---|
| Status | Accepted |
| Date | 2026-12-28 |
| Deciders | Omajuwa Okotie (OO) |
| Work item | AB#34 (Phase 1) |

## Context

Phase 1 moves SterlingLine's Azure estate into Terraform. State files record the full
shape of the estate and can contain secrets, so a leaked or corrupted state is a security
incident and a lost one stops all change. Four environments are planned (dev, staging,
prod, dr). The lab runs on a personal subscription with a GBP 20 monthly budget.

## Decision

1. **Bootstrap state in HCP Terraform.** `infra/bootstrap/` creates the state storage, so
   its own state cannot live there. It uses HCP Terraform (organisation `sterlingline`,
   workspace `sterlingline-bootstrap`, Local execution), like `platform/` (ADR-0001).
2. **Environment state in Azure Blob Storage, two accounts.** `sttfstatenp<suffix>` holds
   dev and staging; `sttfstatepr<suffix>` holds prod and dr. A mistake or a compromised
   credential in non-production cannot read or overwrite production state. One key per
   environment (`dev.tfstate`, `staging.tfstate`, `prod.tfstate`, `dr.tfstate`) in a
   private `tfstate` container.
3. **Entra ID only.** Account keys and SAS are disabled; backends use
   `use_azuread_auth = true`; access is the Storage Blob Data Contributor role.
4. **Protection:** TLS 1.2 minimum, no public blob access, infrastructure (double)
   encryption, GRS replication, blob versioning, 30-day soft delete for blobs and
   containers, a CanNotDelete lock, `prevent_destroy`, and a firewall that denies all
   but the engineer's current public IP (set by `scripts/infra.sh`).
5. **Apply dev only.** Staging, prod and dr are written and planned, never applied, in
   the lab. AKS is planned in every environment and applied nowhere. This keeps the
   monthly cost inside the GBP 20 budget while proving every environment's code.
6. **Import, never recreate.** Resources that existed before Terraform (the GBP 20 budget,
   the import-drill resource group) are brought in with `import` blocks. Recreating a
   live resource means downtime or lost data; importing only records that it exists.

## Checkov findings accepted on the state accounts

| Check | Reason |
|---|---|
| CKV_AZURE_59, CKV2_AZURE_33 (public endpoint, no private endpoint) | Terraform runs on the Mac and the lab agent, neither inside an Azure network. The firewall denies everything except allow-listed IPs. Revisit when runs move into Azure. |
| CKV2_AZURE_1 (no customer-managed key) | The key would live in a Key Vault whose own state is stored here (a circular dependency). Infrastructure encryption gives a second layer instead. |
| CKV_AZURE_33 (queue logging) | The queue service is not used. |
| CKV2_AZURE_21 (blob read logging) | Added in step 7b, once the Log Analytics workspace exists. |

## Alternatives considered

- **All state in HCP Terraform:** simplest, but the brief asks for Azure-native state, and
  the free tier's limits on users and runs would bind later. Kept only for bootstrap.
- **One storage account, a container per environment:** one role assignment or one key
  leak exposes every environment. Rejected.
- **Applying all four environments:** proves more, but would cost several times the
  budget, mostly in AKS and private endpoints. Rejected for the lab.

## Consequences

- The engineer's public IP must be on the firewall; if it changes, re-apply bootstrap.
- Role assignments take a few minutes to apply after the first bootstrap.
- Prod and dr are proven by plan only, so their first real apply happens with the
  pipeline's identity (step 8), not by hand.
