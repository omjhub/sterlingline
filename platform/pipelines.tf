# ---------------------------------------------------------------------------
# Step 8: the infrastructure pipeline, the nightly drift check, the dev environment and
# its approval, and exactly which pipeline may use which connection.
# ---------------------------------------------------------------------------

# Non-secret IDs the pipelines need to sign in. Written here so they always match what
# exists; nobody copies an ID by hand.
resource "azuredevops_variable_group" "infra" {
  project_id   = azuredevops_project.sterlingline.id
  name         = "sterlingline-infra"
  description  = "Client and service connection IDs of the pipeline identities (not secrets). Managed by Terraform (platform/)."
  allow_access = false # only the pipelines authorised below may read it

  variable {
    name  = "ARM_TENANT_ID"
    value = data.azurerm_client_config.current.tenant_id
  }

  variable {
    name  = "ARM_SUBSCRIPTION_ID"
    value = var.subscription_id
  }

  # e.g. PLAN_DEV_CLIENT_ID, PLAN_DEV_SC_ID, APPLY_DEV_CLIENT_ID, APPLY_DEV_SC_ID
  dynamic "variable" {
    for_each = local.identities
    content {
      name  = "${upper(variable.value.purpose)}_${upper(variable.value.env)}_CLIENT_ID"
      value = azurerm_user_assigned_identity.pipeline[variable.key].client_id
    }
  }

  dynamic "variable" {
    for_each = local.identities
    content {
      name  = "${upper(variable.value.purpose)}_${upper(variable.value.env)}_SC_ID"
      value = azuredevops_serviceendpoint_azurerm.pipeline[variable.key].id
    }
  }
}

# ----- The dev environment: where applies happen, behind two checks -----------------

resource "azuredevops_environment" "dev" {
  project_id  = azuredevops_project.sterlingline.id
  name        = "sterlingline-dev"
  description = "Azure dev environment. Applies need an approval and come from main only. Managed by Terraform (platform/)."
}

data "azuredevops_group" "project_administrators" {
  project_id = azuredevops_project.sterlingline.id
  name       = "Project Administrators"
}

# A person reads the plan in the run summary before anything changes. While one engineer
# works alone the requester may approve (risk R07); set requester_can_approve = false
# when a second engineer joins.
resource "azuredevops_check_approval" "dev" {
  project_id            = azuredevops_project.sterlingline.id
  target_resource_id    = azuredevops_environment.dev.id
  target_resource_type  = "environment"
  approvers             = [data.azuredevops_group.project_administrators.origin_id]
  requester_can_approve = true
  instructions          = "Open the run's Extensions tab, read the dev plan and the Conftest result, then approve only if every change is expected."
  timeout               = 1440 # one day, then the run stops
}

# Only main may deploy to dev, whatever a pipeline file on another branch says.
resource "azuredevops_check_branch_control" "dev_environment" {
  project_id           = azuredevops_project.sterlingline.id
  display_name         = "main only"
  target_resource_id   = azuredevops_environment.dev.id
  target_resource_type = "environment"
  allowed_branches     = "refs/heads/main"
}

# The same rule on every apply connection, so a branch cannot borrow it either.
resource "azuredevops_check_branch_control" "apply_connections" {
  for_each = { for k, v in local.identities : k => v if v.purpose == "apply" }

  project_id           = azuredevops_project.sterlingline.id
  display_name         = "main only"
  target_resource_id   = azuredevops_serviceendpoint_azurerm.pipeline[each.key].id
  target_resource_type = "endpoint"
  allowed_branches     = "refs/heads/main"
}

# ----- Pipelines ----------------------------------------------------------------------

resource "azuredevops_build_definition" "infra" {
  project_id              = azuredevops_project.sterlingline.id
  name                    = "sterlingline-infra"
  path                    = "\\"
  job_authorization_scope = "project"
  queue_status            = "enabled"

  repository {
    repo_type             = "GitHub"
    repo_id               = "${var.github_owner}/${var.repository_name}"
    branch_name           = "main"
    yml_path              = "azure-pipelines/infra.yml"
    service_connection_id = data.azuredevops_serviceendpoint_github.app.id
    report_build_status   = true
  }

  ci_trigger {
    use_yaml = true
  }

  pull_request_trigger {
    use_yaml       = true
    initial_branch = "main"

    forks {
      enabled       = false
      share_secrets = false
    }
  }

  lifecycle {
    ignore_changes = [job_authorization_scope] # see azuredevops_build_definition.ci
  }
}

resource "azuredevops_build_definition" "drift" {
  project_id              = azuredevops_project.sterlingline.id
  name                    = "sterlingline-drift"
  path                    = "\\"
  job_authorization_scope = "project"
  queue_status            = "enabled"

  repository {
    repo_type             = "GitHub"
    repo_id               = "${var.github_owner}/${var.repository_name}"
    branch_name           = "main"
    yml_path              = "azure-pipelines/drift.yml"
    service_connection_id = data.azuredevops_serviceendpoint_github.app.id
    report_build_status   = false
  }

  # The nightly schedule is in drift.yml; no CI or pull request runs.
  ci_trigger {
    use_yaml = true
  }

  lifecycle {
    ignore_changes = [job_authorization_scope]
  }
}

# Step 9: tests for SterlingLine's own security tool. Path-filtered in slsec.yml, so it is
# not a required check (a required check that only runs for some paths would block every
# other pull request); the tool's rules gate merges through sterlingline-infra instead.
resource "azuredevops_build_definition" "slsec" {
  project_id              = azuredevops_project.sterlingline.id
  name                    = "sterlingline-slsec"
  path                    = "\\"
  job_authorization_scope = "project"
  queue_status            = "enabled"

  repository {
    repo_type             = "GitHub"
    repo_id               = "${var.github_owner}/${var.repository_name}"
    branch_name           = "main"
    yml_path              = "azure-pipelines/slsec.yml"
    service_connection_id = data.azuredevops_serviceendpoint_github.app.id
    report_build_status   = true
  }

  ci_trigger {
    use_yaml = true
  }

  pull_request_trigger {
    use_yaml       = true
    initial_branch = "main"

    forks {
      enabled       = false
      share_secrets = false
    }
  }

  lifecycle {
    ignore_changes = [job_authorization_scope]
  }
}

# ----- Who may use what ----------------------------------------------------------------
# Each pipeline is authorised for exactly the resources it uses, never "all pipelines".

locals {
  pipeline_resources = merge(
    {
      infra_queue  = { pipeline = "infra", type = "queue", id = data.azuredevops_agent_queue.lab.id }
      infra_github = { pipeline = "infra", type = "endpoint", id = data.azuredevops_serviceendpoint_github.app.id }
      infra_vars   = { pipeline = "infra", type = "variablegroup", id = azuredevops_variable_group.infra.id }
      infra_dev    = { pipeline = "infra", type = "environment", id = azuredevops_environment.dev.id }
      drift_queue  = { pipeline = "drift", type = "queue", id = data.azuredevops_agent_queue.lab.id }
      drift_github = { pipeline = "drift", type = "endpoint", id = data.azuredevops_serviceendpoint_github.app.id }
      drift_vars   = { pipeline = "drift", type = "variablegroup", id = azuredevops_variable_group.infra.id }
      drift_sc     = { pipeline = "drift", type = "endpoint", id = azuredevops_serviceendpoint_azurerm.pipeline["dev-plan"].id }
      slsec_queue  = { pipeline = "slsec", type = "queue", id = data.azuredevops_agent_queue.lab.id }
      slsec_github = { pipeline = "slsec", type = "endpoint", id = data.azuredevops_serviceendpoint_github.app.id }
    },
    # The infrastructure pipeline uses every environment's plan connection and the dev apply connection.
    { for k, v in local.identities : "infra_sc_${k}" => { pipeline = "infra", type = "endpoint", id = azuredevops_serviceendpoint_azurerm.pipeline[k].id } },
  )

  pipeline_ids = {
    infra = azuredevops_build_definition.infra.id
    drift = azuredevops_build_definition.drift.id
    slsec = azuredevops_build_definition.slsec.id
  }
}

resource "azuredevops_pipeline_authorization" "step8" {
  for_each = local.pipeline_resources

  project_id  = azuredevops_project.sterlingline.id
  resource_id = each.value.id
  type        = each.value.type
  pipeline_id = local.pipeline_ids[each.value.pipeline]
}
