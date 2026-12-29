output "resource_group" {
  value = module.landing_zone.resource_group_name
}

output "key_vault_uri" {
  value = module.key_vault.uri
}

output "log_analytics_id" {
  value = module.log_analytics.id
}

output "aks_id" {
  value = module.aks.id
}

output "kyc_blob_endpoint" {
  value = module.kyc_bucket.blob_endpoint
}
