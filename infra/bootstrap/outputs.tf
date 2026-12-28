output "state_storage_accounts" {
  description = "Where each environment's backend block points."
  value       = { for k, sa in azurerm_storage_account.tfstate : k => sa.name }
}

output "state_resource_group" {
  value = azurerm_resource_group.tfstate.name
}
