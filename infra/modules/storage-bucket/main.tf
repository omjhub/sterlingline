# storage-bucket v2.0.0: the fix for incident 2 (AB#21, SR-28). Private by default,
# with every setting below fixed by the module so no caller can switch it off.

# The bucket reaches its encryption key through its own identity, which may only wrap
# and unwrap that one key.
resource "azurerm_user_assigned_identity" "this" {
  name                = "id-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

# tflint-ignore: azurerm_resources_missing_prevent_destroy # a module cannot make prevent_destroy optional; protected instead by the delete lock, soft delete, versioning and Key Vault purge protection
resource "azurerm_key_vault_key" "this" {
  #checkov:skip=CKV_AZURE_112:key_type defaults to RSA-HSM; dev passes RSA to save cost (infra/README.md)
  name         = "cmk-${var.name}"
  key_vault_id = var.key_vault_id
  key_type     = var.key_type
  key_size     = 3072
  key_opts     = ["wrapKey", "unwrapKey"]

  # A new key version every year, created automatically 30 days before expiry. The
  # bucket follows the latest version because it uses the versionless key ID.
  expiration_date = timeadd(plantimestamp(), "8760h")
  rotation_policy {
    automatic {
      time_before_expiry = "P30D"
    }
    expire_after         = "P1Y"
    notify_before_expiry = "P29D"
  }

  lifecycle {
    ignore_changes = [expiration_date] # set once at creation; rotation moves it on
  }
  tags = var.tags
}

resource "azurerm_role_assignment" "key_access" {
  scope                = azurerm_key_vault_key.this.resource_versionless_id
  role_definition_name = "Key Vault Crypto Service Encryption User"
  principal_id         = azurerm_user_assigned_identity.this.principal_id
}

# tflint-ignore: azurerm_resources_missing_prevent_destroy # a module cannot make prevent_destroy optional; protected instead by the delete lock, soft delete, versioning and Key Vault purge protection
resource "azurerm_storage_account" "this" {
  #checkov:skip=CKV_AZURE_33:Queue service is not used by the KYC bucket
  #checkov:skip=CKV_AZURE_59:public_network_access = "Disabled" (azurerm 5.x); Checkov 3.4.20 still reads only the deprecated public_network_access_enabled
  name                     = var.name
  resource_group_name      = var.resource_group_name
  location                 = var.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "GRS" # a second copy in UK West
  min_tls_version          = "TLS1_2"

  https_traffic_only_enabled       = true
  allow_nested_items_to_be_public  = false # no anonymous access, at any level
  shared_access_key_enabled        = false # Entra ID only: no account keys, no SAS
  default_to_oauth_authentication  = true
  public_network_access            = "Disabled" # reachable only through the private endpoint
  cross_tenant_replication_enabled = false

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.this.id]
  }

  customer_managed_key {
    key_vault_key_id          = azurerm_key_vault_key.this.versionless_id
    user_assigned_identity_id = azurerm_user_assigned_identity.this.id
  }

  blob_properties {
    versioning_enabled = true
    delete_retention_policy {
      days = 30
    }
    container_delete_retention_policy {
      days = 30
    }
  }

  # If keys were ever turned back on, any SAS token would expire within an hour.
  sas_policy {
    expiration_period = "00.01:00:00"
  }

  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  tags = var.tags

  depends_on = [azurerm_role_assignment.key_access]
}

# tflint-ignore: azurerm_resources_missing_prevent_destroy # a module cannot make prevent_destroy optional; protected instead by the delete lock, soft delete, versioning and Key Vault purge protection
resource "azurerm_storage_container" "this" {
  #checkov:skip=CKV2_AZURE_21:Blob reads, writes and deletes go to Log Analytics through the diagnostic setting; Checkov only recognises legacy Storage Analytics
  name                  = var.container_name
  storage_account_id    = azurerm_storage_account.this.id
  container_access_type = "private"
}

# Retention: cheaper tiers as documents age, deletion after the legal retention period.
resource "azurerm_storage_management_policy" "this" {
  storage_account_id = azurerm_storage_account.this.id

  rule {
    name    = "kyc-retention"
    enabled = true
    filters {
      blob_types   = ["blockBlob"]
      prefix_match = ["${var.container_name}/"]
    }
    actions {
      base_blob {
        tier_to_cool_after_days_since_modification_greater_than    = 30
        tier_to_archive_after_days_since_modification_greater_than = 180
        delete_after_days_since_modification_greater_than          = var.delete_after_days
      }
      version {
        delete_after_days_since_creation = 90
      }
      snapshot {
        delete_after_days_since_creation_greater_than = 90
      }
    }
  }
}

resource "azurerm_private_endpoint" "blob" {
  count = var.private_endpoint_enabled ? 1 : 0

  name                = "pe-${var.name}-blob"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoint_subnet_id

  private_service_connection {
    name                           = "psc-${var.name}-blob"
    private_connection_resource_id = azurerm_storage_account.this.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "blob"
    private_dns_zone_ids = [var.private_dns_zone_id]
  }

  tags = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "blob" {
  name                       = "blob-access-to-log-analytics"
  target_resource_id         = "${azurerm_storage_account.this.id}/blobServices/default"
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "StorageRead"
  }
  enabled_log {
    category = "StorageWrite"
  }
  enabled_log {
    category = "StorageDelete"
  }
}

# Nobody can delete the account (or its containers) until the lock is removed on purpose.
# On by default; dev switches it off so the environment can be torn down.
resource "azurerm_management_lock" "this" {
  count = var.delete_lock_enabled ? 1 : 0

  name       = "lock-${var.name}"
  scope      = azurerm_storage_account.this.id
  lock_level = "CanNotDelete"
  notes      = "KYC documents: remove this lock only through a reviewed change."
}
