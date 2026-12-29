data "azurerm_client_config" "current" {}

locals {
  env    = "prod"
  name   = "sterlingline-${local.env}"
  suffix = substr(sha1(var.subscription_id), 0, 6) # same rule as the bootstrap
  tags = {
    project     = "sterlingline"
    environment = local.env
    managed-by  = "terraform"
    owner       = "omajuwa-okotie"
    data-class  = "internal" # resources holding personal data override this (SL-008)
  }
}

module "landing_zone" {
  source        = "../../modules/landing-zone"
  name          = local.name
  location      = "uksouth"
  address_space = "10.30.0.0/16"
  tags          = local.tags
}

module "log_analytics" {
  source              = "../../modules/log-analytics"
  name                = local.name
  resource_group_name = module.landing_zone.resource_group_name
  location            = module.landing_zone.location
  retention_in_days   = 90
  tags                = local.tags
}

module "key_vault" {
  source                     = "../../modules/key-vault"
  name                       = "kv-sl-${local.env}-${local.suffix}"
  resource_group_name        = module.landing_zone.resource_group_name
  location                   = module.landing_zone.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  allowed_ips                = var.allowed_ips
  administrator_object_ids   = var.key_vault_administrator_object_ids
  log_analytics_workspace_id = module.log_analytics.id
  soft_delete_retention_days = 90
  tags                       = local.tags
}

module "private_dns" {
  source              = "../../modules/dns-zone"
  resource_group_name = module.landing_zone.resource_group_name
  zones               = ["privatelink.blob.core.windows.net", "privatelink.vaultcore.azure.net"]
  vnet_ids            = { (local.env) = module.landing_zone.vnet_id }
  tags                = local.tags
}

module "aks" {
  source                     = "../../modules/aks"
  enabled                    = true
  name                       = local.name
  resource_group_name        = module.landing_zone.resource_group_name
  location                   = module.landing_zone.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  subnet_id                  = module.landing_zone.subnet_ids["workloads"]
  log_analytics_workspace_id = module.log_analytics.id
  sku_tier                   = "Standard"
  tags                       = local.tags
}
