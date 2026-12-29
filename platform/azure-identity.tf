# ---------------------------------------------------------------------------
# Step 8: how pipelines sign in to Azure, with no secret anywhere (AB#23, risk R06).
#
# Each environment gets a user-assigned managed identity for plans (read-only) and, where
# the lab applies, a second one for applies. Each identity trusts exactly one Azure DevOps
# service connection through a federated credential (workload identity federation): the
# pipeline asks Azure DevOps for a short-lived token, Entra ID checks it against the
# credential's issuer and subject, and returns an Azure token. Nothing can be leaked
# because nothing is stored.
# ---------------------------------------------------------------------------

locals {
  azure_suffix = substr(sha1(var.subscription_id), 0, 6) # same rule as infra/ (ADR-0003)
  state_rg_id  = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-tfstate"

  # Where each environment's state lives (ADR-0003) and whether the lab applies it.
  environments = {
    dev     = { state_account = "sttfstatenp${local.azure_suffix}", applied = true }
    staging = { state_account = "sttfstatenp${local.azure_suffix}", applied = false }
    prod    = { state_account = "sttfstatepr${local.azure_suffix}", applied = false }
    dr      = { state_account = "sttfstatepr${local.azure_suffix}", applied = false }
  }

  # "dev-plan", "dev-apply", "staging-plan", ...: one identity and one service connection each.
  identities = merge(
    { for env, e in local.environments : "${env}-plan" => { env = env, purpose = "plan", state_account = e.state_account } },
    { for env, e in local.environments : "${env}-apply" => { env = env, purpose = "apply", state_account = e.state_account } if e.applied },
  )

  azure_tags = {
    project     = "sterlingline"
    environment = "shared"
    managed-by  = "terraform"
    owner       = "omajuwa-okotie"
    data-class  = "internal"
  }

  # Built-in role IDs (the same in every tenant), used in the conditions below.
  role_ids = {
    key_vault_administrator                  = "00482a5a-887f-4fb3-b363-3b7fe8e74483"
    key_vault_crypto_service_encryption_user = "e147488a-f6f5-4113-8e2d-b22465e65bf6"
  }
}

data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {
  subscription_id = var.subscription_id
}

resource "azurerm_resource_group" "pipelines" {
  name     = "rg-sterlingline-pipelines"
  location = "uksouth"
  tags     = local.azure_tags
}

resource "azurerm_user_assigned_identity" "pipeline" {
  for_each = local.identities

  name                = "id-sterlingline-${each.key}"
  resource_group_name = azurerm_resource_group.pipelines.name
  location            = azurerm_resource_group.pipelines.location
  tags                = merge(local.azure_tags, { environment = each.value.env, purpose = "pipeline-${each.value.purpose}" })
}

# The service connection the pipeline names in AzureCLI@2. "Manual" workload identity
# federation: Terraform creates the identity, so no Entra app registration (and no
# Application Administrator role) is needed.
resource "azuredevops_serviceendpoint_azurerm" "pipeline" {
  for_each = local.identities

  project_id                             = azuredevops_project.sterlingline.id
  service_endpoint_name                  = "sc-sterlingline-${each.key}"
  description                            = "${each.value.env} ${each.value.purpose} identity (${each.value.purpose == "plan" ? "read-only" : "main branch only"}). Workload identity federation, no secret. Managed by Terraform (platform/)."
  service_endpoint_authentication_scheme = "WorkloadIdentityFederation"

  credentials {
    serviceprincipalid = azurerm_user_assigned_identity.pipeline[each.key].client_id
  }

  azurerm_spn_tenantid      = data.azurerm_client_config.current.tenant_id
  azurerm_subscription_id   = var.subscription_id
  azurerm_subscription_name = data.azurerm_subscription.current.display_name
}

# The trust: this identity accepts tokens only for this one service connection.
resource "azurerm_federated_identity_credential" "pipeline" {
  for_each = local.identities

  name                      = "ado-sc-sterlingline-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.pipeline[each.key].id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = azuredevops_serviceendpoint_azurerm.pipeline[each.key].workload_identity_federation_issuer
  subject                   = azuredevops_serviceendpoint_azurerm.pipeline[each.key].workload_identity_federation_subject
}

# ----- What each identity may do -------------------------------------------------------

# Every identity reads the subscription's resources, which a plan needs. In a real estate
# each environment is its own subscription, so this is "read your own environment".
resource "azurerm_role_assignment" "reader" {
  for_each = local.identities

  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: read resources to plan"
}

# State: plan identities read their own environment's state blob and nothing else. Plans
# run with -lock=false, so they never need write access. The condition (Azure ABAC)
# narrows the role from the whole container to one blob.
resource "azurerm_role_assignment" "state_read" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "plan" }

  scope                = "${local.state_rg_id}/providers/Microsoft.Storage/storageAccounts/${each.value.state_account}/blobServices/default/containers/tfstate"
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: read ${each.value.env}.tfstate only"
  condition_version    = "2.0"
  condition            = <<-CONDITION
    (
     (
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read'} AND NOT SubOperationMatches{'Blob.List'})
     )
     OR
     (
      @Resource[Microsoft.Storage/storageAccounts/blobServices/containers/blobs:path] StringEquals '${each.value.env}.tfstate'
     )
    )
  CONDITION
}

# Apply identities read and write (and lock, with a lease) their own state blob only.
resource "azurerm_role_assignment" "state_write" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "apply" }

  scope                = "${local.state_rg_id}/providers/Microsoft.Storage/storageAccounts/${each.value.state_account}/blobServices/default/containers/tfstate"
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: read and write ${each.value.env}.tfstate only"
  condition_version    = "2.0"
  condition            = <<-CONDITION
    (
     (
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read'} AND NOT SubOperationMatches{'Blob.List'})
      AND
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/write'})
      AND
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/add/action'})
      AND
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/delete'})
     )
     OR
     (
      @Resource[Microsoft.Storage/storageAccounts/blobServices/containers/blobs:path] StringEquals '${each.value.env}.tfstate'
     )
    )
  CONDITION
}

# A plan refreshes the KYC key, which is a Key Vault data-plane read. Only metadata:
# Key Vault Reader cannot read secret values or use keys. Applied environments only,
# because the resource group must exist to be a scope.
resource "azurerm_role_assignment" "key_vault_read" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "plan" && local.environments[v.env].applied }

  scope                = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-${each.value.env}"
  role_definition_name = "Key Vault Reader"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: read Key Vault metadata to plan"
}

# Apply identities change resources in their own environment's resource group only.
resource "azurerm_role_assignment" "contributor" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "apply" }

  scope                = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-${each.value.env}"
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: change ${each.value.env} resources"
}

# Create and rotate the KYC customer-managed key.
resource "azurerm_role_assignment" "key_vault_crypto" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "apply" }

  scope                = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-${each.value.env}"
  role_definition_name = "Key Vault Crypto Officer"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: manage the KYC key"
}

# The environment's code grants two roles (Key Vault Administrator to named people, and
# Crypto Service Encryption User to the KYC bucket's identity). The pipeline may grant
# those two roles and no others: it cannot make anything Owner or Contributor.
resource "azurerm_role_assignment" "rbac_constrained" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "apply" }

  scope                = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-${each.value.env}"
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = azurerm_user_assigned_identity.pipeline[each.key].principal_id
  principal_type       = "ServicePrincipal"
  description          = "sterlingline ${each.key}: grant only the two roles the ${each.value.env} code uses"
  condition_version    = "2.0"
  condition            = <<-CONDITION
    (
     (
      !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
     )
     OR
     (
      @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.role_ids.key_vault_administrator}, ${local.role_ids.key_vault_crypto_service_encryption_user}}
     )
    )
    AND
    (
     (
      !(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})
     )
     OR
     (
      @Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.role_ids.key_vault_administrator}, ${local.role_ids.key_vault_crypto_service_encryption_user}}
     )
    )
  CONDITION
}
