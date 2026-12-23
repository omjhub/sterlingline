# ---------------------------------------------------------------------------
# Azure DevOps: Boards for work tracking, Pipelines for CI/CD.
# Code lives on GitHub; Azure Repos is switched off for this project.
# ---------------------------------------------------------------------------

resource "azuredevops_project" "sterlingline" {
  name               = var.azdo_project_name
  description        = "SterlingLine secure payments platform. Code: github.com/${var.github_owner}/${var.repository_name}. Managed by Terraform (platform/)."
  visibility         = "private"
  version_control    = "Git"
  work_item_template = var.azdo_process_name

  # Project services (Repos off, Test Plans off) are not managed here: the
  # Feature Management API needs the vso.features scopes, which a custom-scoped
  # PAT cannot be given in the Azure DevOps UI. They are set once by hand
  # (Project settings, Overview, Azure DevOps services) and recorded in ADR-0001.

  lifecycle {
    # Deleting the project would delete every work item and pipeline run.
    prevent_destroy = true
    # The process was chosen when the project was set up; changing it in code
    # could force the project to be replaced.
    ignore_changes = [work_item_template]
  }
}

# Pipeline security settings for the project (hardening).
resource "azuredevops_project_pipeline_settings" "sterlingline" {
  project_id = azuredevops_project.sterlingline.id

  enforce_job_scope                    = true
  enforce_job_scope_for_release        = true
  enforce_referenced_repo_scoped_token = true
  enforce_settable_var                 = true
  publish_pipeline_metadata            = false
  status_badges_are_private            = true
}

# The self-hosted agent pool's queue in this project (created when the pool
# was added to the project). Read, not managed.
data "azuredevops_agent_queue" "lab" {
  project_id = azuredevops_project.sterlingline.id
  name       = var.agent_pool_name
}

# The GitHub App service connection. Microsoft does not allow it to be created
# by code: it is created once when the Azure Pipelines GitHub App is installed.
data "azuredevops_serviceendpoint_github" "app" {
  project_id            = azuredevops_project.sterlingline.id
  service_endpoint_name = var.github_service_connection_name
}

# CI: runs on every pull request to main and every push to main.
resource "azuredevops_build_definition" "ci" {
  project_id              = azuredevops_project.sterlingline.id
  name                    = "sterlingline-ci"
  path                    = "\\"
  job_authorization_scope = "project"
  queue_status            = "enabled"

  repository {
    repo_type             = "GitHub"
    repo_id               = "${var.github_owner}/${var.repository_name}"
    branch_name           = "main"
    yml_path              = "azure-pipelines/ci.yml"
    service_connection_id = data.azuredevops_serviceendpoint_github.app.id
    report_build_status   = true
  }

  ci_trigger {
    use_yaml = true
  }

  pull_request_trigger {
    use_yaml       = true
    initial_branch = "main"

    # Never build pull requests from forks on the self-hosted agent: that
    # would let anyone on the internet run code on our machine.
    forks {
      enabled       = false
      share_secrets = false
    }
  }

  lifecycle {
    # For YAML pipelines Azure DevOps keeps reporting "projectCollection" here;
    # the effective scope is enforced by enforce_job_scope = true in
    # azuredevops_project_pipeline_settings, so this field is ignored to avoid
    # a permanent false difference in every plan.
    ignore_changes = [job_authorization_scope]
  }
}

# Authorise only this pipeline (not all pipelines) to use the agent pool and
# the GitHub connection.
resource "azuredevops_pipeline_authorization" "ci_queue" {
  project_id  = azuredevops_project.sterlingline.id
  resource_id = data.azuredevops_agent_queue.lab.id
  type        = "queue"
  pipeline_id = azuredevops_build_definition.ci.id
}

resource "azuredevops_pipeline_authorization" "ci_github" {
  project_id  = azuredevops_project.sterlingline.id
  resource_id = data.azuredevops_serviceendpoint_github.app.id
  type        = "endpoint"
  pipeline_id = azuredevops_build_definition.ci.id
}
