output "id" {
  description = "Resource ID, used as the target of diagnostic settings."
  value       = azurerm_log_analytics_workspace.this.id
}

output "workspace_id" {
  description = "The workspace (customer) ID used by agents."
  value       = azurerm_log_analytics_workspace.this.workspace_id
}
