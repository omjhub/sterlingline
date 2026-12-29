data "azurerm_client_config" "current" {}

locals {
  # Storage account names are global across all of Azure, so add a short suffix that
  # is stable for this subscription (the first 6 hex characters of its ID's SHA-1).
  suffix = substr(sha1(var.subscription_id), 0, 6)

  # Two accounts, so a mistake in a non-production stack can never touch prod's state.
  #   nonprod: dev and staging    prod: prod and dr
  state_accounts = {
    nonprod = "sttfstatenp${local.suffix}"
    prod    = "sttfstatepr${local.suffix}"
  }
}

resource "azurerm_resource_group" "tfstate" {
  name     = "rg-sterlingline-tfstate"
  location = var.location
  tags     = var.tags
}

# State files hold the full shape of the estate and sometimes secrets, so they get
# the same care as a password store.
resource "azurerm_storage_account" "tfstate" {
  for_each = local.state_accounts

  # Checkov findings accepted on purpose; each reason is recorded in ADR-0003.
  #checkov:skip=CKV_AZURE_59:Public endpoint needed by the Mac and the lab agent; the firewall denies all but allowed_ips
  #checkov:skip=CKV2_AZURE_33:No private endpoint until the pipeline runs inside Azure; firewall allow-list instead
  #checkov:skip=CKV2_AZURE_1:A CMK would sit in a Key Vault whose state lives here; infrastructure encryption is on instead
  #checkov:skip=CKV_AZURE_33:Queue service is not used in the state accounts

  name                     = each.value
  resource_group_name      = azurerm_resource_group.tfstate.name
  location                 = azurerm_resource_group.tfstate.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "GRS" # a second copy in UK West; state is a few KB, so cost is negligible

  min_tls_version                   = "TLS1_2"
  https_traffic_only_enabled        = true
  shared_access_key_enabled         = false # Entra ID only: no account keys, no SAS
  default_to_oauth_authentication   = true
  allow_nested_items_to_be_public   = false # no anonymous blob access, ever
  cross_tenant_replication_enabled  = false
  infrastructure_encryption_enabled = true # a second layer of encryption at rest

  blob_properties {
    versioning_enabled = true # every state version can be recovered

    delete_retention_policy {
      days = 30 # a deleted state blob can be undeleted for 30 days
    }
    container_delete_retention_policy {
      days = 30
    }
  }

  # Firewall: deny everything except the allow-listed addresses.
  network_rules {
    default_action = "Deny"
    ip_rules       = var.allowed_ips
    bypass         = ["AzureServices"]
  }

  tags = merge(var.tags, { purpose = "terraform-state", environment = each.key })

  # Two independent guards: Terraform refuses to plan a destroy, and the Azure delete
  # lock below refuses a delete from anywhere else (portal, CLI, another tool).
  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_storage_container" "tfstate" {
  for_each = azurerm_storage_account.tfstate

  #checkov:skip=CKV2_AZURE_21:Blob reads, writes and deletes go to Log Analytics through the diagnostic setting below; Checkov only recognises the legacy Storage Analytics logging

  name                  = "tfstate"
  storage_account_id    = each.value.id
  container_access_type = "private"
}

# With account keys disabled, reading and writing state needs an Entra ID data role.
resource "azurerm_role_assignment" "state_data" {
  for_each = azurerm_storage_account.tfstate

  scope                = each.value.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# A delete lock: removing a state account takes a deliberate, separate step.
resource "azurerm_management_lock" "tfstate" {
  for_each = azurerm_storage_account.tfstate

  name       = "do-not-delete-terraform-state"
  scope      = each.value.id
  lock_level = "CanNotDelete"
  notes      = "Holds Terraform state for SterlingLine. Remove this lock only through a reviewed change."
}

# Who read, wrote or deleted state, and when: every blob operation on both state
# accounts goes to the platform Log Analytics workspace (step 7b).
module "platform_logs" {
  source              = "../modules/log-analytics"
  name                = "sterlingline-platform"
  resource_group_name = azurerm_resource_group.tfstate.name
  location            = azurerm_resource_group.tfstate.location
  retention_in_days   = 90 # access to state is security evidence
  tags                = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "state_blobs" {
  for_each = azurerm_storage_account.tfstate

  name                       = "state-access-to-log-analytics"
  target_resource_id         = "${each.value.id}/blobServices/default"
  log_analytics_workspace_id = module.platform_logs.id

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
