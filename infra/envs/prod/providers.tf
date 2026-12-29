provider "azurerm" {
  features {
    key_vault {
      # Never purge on destroy: a destroyed vault stays recoverable (purge protection).
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }
  subscription_id     = var.subscription_id
  storage_use_azuread = true

  # Register exactly the resource providers this stack uses, so a fresh subscription
  # works without a manual step (step 7a needed one) and nothing else is switched on.
  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Storage",
    "Microsoft.KeyVault",
    "Microsoft.Network",
    "Microsoft.OperationalInsights",
    "Microsoft.Insights",
    "Microsoft.ManagedIdentity",
    "Microsoft.ContainerService",
  ]
}
