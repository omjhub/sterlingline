# Central log store for one environment: platform logs, Key Vault audit events, storage
# access logs and (later) AKS. Sentinel and the KQL detections in Phase 4 read from it.
resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${var.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.retention_in_days
  daily_quota_gb      = var.daily_quota_gb

  # Only Entra ID sign-in can query or send data; the shared workspace keys are not used.
  local_authentication_enabled = false

  tags = var.tags
}
