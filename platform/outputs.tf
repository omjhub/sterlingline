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
