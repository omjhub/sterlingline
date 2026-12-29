output "id" {
  value = try(azurerm_kubernetes_cluster.this[0].id, null)
}

output "oidc_issuer_url" {
  description = "For workload identity federation (Phase 3)."
  value       = try(azurerm_kubernetes_cluster.this[0].oidc_issuer_url, null)
}
