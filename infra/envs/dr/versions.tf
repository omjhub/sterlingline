terraform {
  required_version = ">= 1.14.0"

  # Planned only in the lab (ADR-0003). UK West, so a UK South outage does not take it down.
  # State: Azure Blob, Entra ID only (no account keys), one key per environment.
  backend "azurerm" {
    resource_group_name  = "rg-sterlingline-tfstate"
    storage_account_name = "sttfstateprdf06a3"
    container_name       = "tfstate"
    key                  = "dr.tfstate"
    use_azuread_auth     = true
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}
