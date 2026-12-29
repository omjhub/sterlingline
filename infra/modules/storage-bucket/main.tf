# storage-bucket v1.0.0: THE CLIENT'S ORIGINAL SETTINGS, rebuilt on purpose (AB#21,
# incident 2). Anyone on the internet can read any file in the container by URL,
# account keys are on, nothing expires and there is no private network path.
# This version exists only to produce the "before" evidence. v2.0.0 replaces it.
resource "azurerm_storage_account" "this" {
  name                     = var.name
  resource_group_name      = var.resource_group_name
  location                 = var.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2" # Azure no longer accepts anything older

  allow_nested_items_to_be_public = true # INSECURE: containers may be made public
  shared_access_key_enabled       = true # INSECURE: account keys and SAS tokens work

  tags = var.tags
}

resource "azurerm_storage_container" "this" {
  name                  = var.container_name
  storage_account_id    = azurerm_storage_account.this.id
  container_access_type = "blob" # INSECURE: any blob can be read anonymously by its URL
}
