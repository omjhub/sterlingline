terraform {
  required_version = ">= 1.14.0"

  # The bootstrap's own state lives in HCP Terraform, like platform/: it creates the
  # storage that every other stack keeps its state in, so it cannot live there itself.
  # Workspace execution mode: Local (plans and applies run on the engineer's Mac).
  cloud {
    organization = "sterlingline"

    workspaces {
      name = "sterlingline-bootstrap"
    }
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }
}
