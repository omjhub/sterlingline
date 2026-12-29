output "id" {
  value = azurerm_storage_account.this.id
}

output "name" {
  value = azurerm_storage_account.this.name
}

output "container_name" {
  value = azurerm_storage_container.this.name
}

output "blob_endpoint" {
  value = azurerm_storage_account.this.primary_blob_endpoint
}

output "key_id" {
  description = "Versionless ID of the customer-managed key."
  value       = azurerm_key_vault_key.this.versionless_id
}
