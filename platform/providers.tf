# GitHub: no token in code or environment. With no token set, the provider
# uses `gh auth token`, so it acts as the engineer signed in to the GitHub CLI.
provider "github" {
  owner = var.github_owner
}

# Azure DevOps: AZDO_ORG_SERVICE_URL and AZDO_PERSONAL_ACCESS_TOKEN are set by
# scripts/platform.sh from the macOS Keychain. The PAT is short-lived (7 days)
# and scoped to what this stack manages. Phase 1 replaces it with a service
# principal using workload identity federation.
provider "azuredevops" {}
