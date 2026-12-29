# Secrets and keys for one environment (SR-28: the customer-managed key for KYC data).
resource "azurerm_key_vault" "this" {
  #checkov:skip=CKV_AZURE_189:Reached from the engineer's Mac; the firewall denies all but allowed_ips (infra/README.md)
  #checkov:skip=CKV2_AZURE_32:Private endpoint added when workloads run in Azure; lab budget goes to the KYC storage endpoint (SR-28)
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  tenant_id           = var.tenant_id
  sku_name            = "premium" # keys can be HSM-backed; the price difference is per operation

  # Access is Azure RBAC only (no legacy access policies), so it is reviewed with every
  # other role assignment.
  rbac_authorization_enabled = true

  # A deleted vault or key can be recovered, and nobody (not even an owner) can purge it
  # early. Required before a key can encrypt storage.
  purge_protection_enabled   = true
  soft_delete_retention_days = var.soft_delete_retention_days

  public_network_access_enabled = true
  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = var.allowed_ips
  }

  tags = var.tags

  # This vault holds the key that encrypts KYC data (step 7c). Destroying the key makes
  # that data unreadable forever, so Terraform refuses to plan a destroy of the vault.
  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_role_assignment" "administrator" {
  for_each = toset(var.administrator_object_ids)

  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = each.value
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  name                       = "to-log-analytics"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category_group = "audit"
  }
  enabled_metric {
    category = "AllMetrics"
  }
}
