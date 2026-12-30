# GitHub: no token in code or environment. With no token set, the provider
# uses `gh auth token`, so it acts as the engineer signed in to the GitHub CLI.
provider "github" {
  owner = var.github_owner
}

# Azure DevOps: AZDO_ORG_SERVICE_URL and AZDO_PERSONAL_ACCESS_TOKEN are set by
# scripts/platform.sh from the macOS Keychain. The PAT is short-lived (7 days)
# and scoped to what this stack manages. The pipelines themselves use no secret
# (azure-identity.tf, workload identity federation); this stack still runs from
# the Mac with the PAT (ADR-0004).
provider "azuredevops" {}

# Azure: the Azure CLI session on the Mac (az login), with the subscription chosen
# by name in scripts/platform.sh. Creates the pipeline identities and their roles.
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id

  # Register only what this stack uses; nothing else is switched on.
  resource_provider_registrations = "none"
  resource_providers_to_register  = ["Microsoft.ManagedIdentity"]
}
