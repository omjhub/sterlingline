terraform {
  required_version = ">= 1.14.0"

  # Applied in the lab. AKS off to control cost (ADR-0003).
  # State: Azure Blob, Entra ID only (no account keys), one key per environment.
  backend "azurerm" {
    resource_group_name  = "rg-sterlingline-tfstate"
    storage_account_name = "sttfstatenpdf06a3"
    container_name       = "tfstate"
    key                  = "dev.tfstate"
    use_azuread_auth     = true
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}
