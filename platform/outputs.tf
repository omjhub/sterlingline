output "repository_url" {
  value = github_repository.sterlingline.html_url
}

output "ruleset_id" {
  value = github_repository_ruleset.main.ruleset_id
}

output "ci_pipeline_id" {
  value = azuredevops_build_definition.ci.id
}

output "azdo_project_id" {
  value = azuredevops_project.sterlingline.id
}

output "infra_pipeline_id" {
  value = azuredevops_build_definition.infra.id
}

output "drift_pipeline_id" {
  value = azuredevops_build_definition.drift.id
}

output "slsec_pipeline_id" {
  value = azuredevops_build_definition.slsec.id
}

output "pipeline_identities" {
  description = "Client ID of each pipeline identity, by service connection."
  value       = { for k, v in azurerm_user_assigned_identity.pipeline : "sc-sterlingline-${k}" => v.client_id }
}
