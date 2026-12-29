data "azurerm_client_config" "current" {}

locals {
  env    = "dev"
  name   = "sterlingline-${local.env}"
  suffix = substr(sha1(var.subscription_id), 0, 6) # same rule as the bootstrap
  tags = {
    project     = "sterlingline"
    environment = local.env
    managed-by  = "terraform"
    owner       = "omajuwa-okotie"
  }
}

module "landing_zone" {
  source        = "../../modules/landing-zone"
  name          = local.name
  location      = "uksouth"
  address_space = "10.10.0.0/16"
  tags          = local.tags
}

module "log_analytics" {
  source              = "../../modules/log-analytics"
  name                = local.name
  resource_group_name = module.landing_zone.resource_group_name
  location            = module.landing_zone.location
  retention_in_days   = 30
  tags                = local.tags
}

module "key_vault" {
  source                     = "../../modules/key-vault"
  name                       = "kv-sl-${local.env}-${local.suffix}"
  resource_group_name        = module.landing_zone.resource_group_name
  location                   = module.landing_zone.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  allowed_ips                = var.allowed_ips
  administrator_object_ids   = [data.azurerm_client_config.current.object_id]
  log_analytics_workspace_id = module.log_analytics.id
  soft_delete_retention_days = 7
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
  enabled                    = false
  name                       = local.name
  resource_group_name        = module.landing_zone.resource_group_name
  location                   = module.landing_zone.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  subnet_id                  = module.landing_zone.subnet_ids["workloads"]
  log_analytics_workspace_id = module.log_analytics.id
  sku_tier                   = "Free"
  tags                       = local.tags
}

# KYC document storage (AB#21). Dummy files only, never real data.
module "kyc_bucket" {
  source              = "../../modules/storage-bucket"
  name                = "stslkycdev${local.suffix}"
  resource_group_name = module.landing_zone.resource_group_name
  location            = module.landing_zone.location
  container_name      = "kyc-documents"
  tags                = merge(local.tags, { data-class = "kyc-dummy" })
}
