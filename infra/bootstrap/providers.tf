# Signs in with the Azure CLI session (az login); no secret in code or environment.
# The subscription is pinned explicitly, so Terraform can never act on another one.
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id

  # Data-plane calls (blobs, containers) use Entra ID, never storage account keys.
  storage_use_azuread = true

  # Register exactly what this stack uses, so a fresh subscription needs no manual step.
  resource_provider_registrations = "none"
  resource_providers_to_register = [
    "Microsoft.Storage",
    "Microsoft.OperationalInsights",
    "Microsoft.Insights",
    "Microsoft.Consumption",
  ]
}
