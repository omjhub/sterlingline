terraform {
  required_version = ">= 1.14.0"

  # State lives in HCP Terraform: encrypted at rest, locked during runs, every
  # version kept. The workspace uses Local execution mode, so plans and applies
  # run on the engineer's Mac with credentials from the Keychain.
  # Phase 1 moves to remote runs triggered by pull requests.
  cloud {
    organization = "sterlingline"

    workspaces {
      name = "sterlingline-platform"
    }
  }

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
    azuredevops = {
      source  = "microsoft/azuredevops"
      version = "~> 1.16"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}
