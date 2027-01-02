# Risk register in Azure Boards, managed as code.
# The SterlingLine Agile process was created by hand in Step 2; the import block
# at the end brings it under Terraform. Its ID is in var.boards_process_id.

locals {
  agile_process_type_id = "adcc42ab-9882-485e-a3ed-7678f01f66bc" # Microsoft's built-in Agile process

  risk_fields = {
    likelihood  = { name = "Likelihood", ref = "Custom.Likelihood", type = "integer", list = "score" }
    impact      = { name = "Impact", ref = "Custom.Impact", type = "integer", list = "score" }
    risk_score  = { name = "Risk score", ref = "Custom.RiskScore", type = "integer", list = null }
    treatment   = { name = "Treatment", ref = "Custom.Treatment", type = "string", list = "treatment" }
    review_date = { name = "Review date", ref = "Custom.ReviewDate", type = "dateTime", list = null }
    threats     = { name = "Linked threats", ref = "Custom.LinkedThreats", type = "string", list = null }
  }
}

resource "azuredevops_workitemtrackingprocess_process" "sterlingline_agile" {
  name                   = "SterlingLine Agile"
  parent_process_type_id = local.agile_process_type_id

  lifecycle {
    prevent_destroy = true
  }
}

resource "azuredevops_workitemtrackingprocess_list" "score" {
  name  = "SterlingLine score 1 to 5"
  type  = "integer"
  items = ["1", "2", "3", "4", "5"]
}

resource "azuredevops_workitemtrackingprocess_list" "treatment" {
  name  = "SterlingLine risk treatment"
  items = ["Reduce", "Accept", "Transfer", "Avoid"]
}

resource "azuredevops_workitemtrackingprocess_workitemtype" "risk" {
  process_id  = azuredevops_workitemtrackingprocess_process.sterlingline_agile.id
  name        = "Risk"
  description = "A business risk with owner, treatment and review date"
}

# Custom fields are organisation-wide; each is then added to the Risk type.
resource "azuredevops_workitemtracking_field" "risk" {
  for_each       = local.risk_fields
  name           = each.value.name
  reference_name = each.value.ref
  type           = each.value.type
  picklist_id = (
    each.value.list == "score" ? azuredevops_workitemtrackingprocess_list.score.id :
    each.value.list == "treatment" ? azuredevops_workitemtrackingprocess_list.treatment.id :
    null
  )
}

# Azure DevOps rejects parallel changes to one work item type (TF401349), so
# scripts/platform.sh applies with -parallelism=1.
resource "azuredevops_workitemtrackingprocess_field" "risk" {
  for_each          = local.risk_fields
  process_id        = azuredevops_workitemtrackingprocess_process.sterlingline_agile.id
  work_item_type_id = azuredevops_workitemtrackingprocess_workitemtype.risk.reference_name
  field_id          = azuredevops_workitemtracking_field.risk[each.key].reference_name
  required          = contains(["likelihood", "impact", "treatment", "review_date"], each.key)
}

# Step 9 (AB#3): the fields were on the Risk type but not on its form, so a Risk could
# only be filled in by CSV import. This group puts them on the Details page, in the middle
# column. The controls are created with the group, in this order.
locals {
  risk_details_page    = [for p in azuredevops_workitemtrackingprocess_workitemtype.risk.pages : p if p.page_type == "custom"][0]
  risk_details_section = one([for s in local.risk_details_page.sections : s if s.id == "Section2"])
  risk_form_order      = ["likelihood", "impact", "risk_score", "treatment", "review_date", "threats"]
}

resource "azuredevops_workitemtrackingprocess_group" "risk_assessment" {
  # Controls can only reference fields that are already on the Risk type.
  depends_on = [azuredevops_workitemtrackingprocess_field.risk]

  process_id                    = azuredevops_workitemtrackingprocess_process.sterlingline_agile.id
  work_item_type_reference_name = azuredevops_workitemtrackingprocess_workitemtype.risk.reference_name
  page_id                       = local.risk_details_page.id
  section_id                    = local.risk_details_section.id
  label                         = "Risk assessment"
  order                         = 0

  dynamic "control" {
    for_each = local.risk_form_order
    content {
      id    = local.risk_fields[control.value].ref
      label = local.risk_fields[control.value].name
    }
  }
}

resource "azuredevops_workitemquery" "open_risks" {
  # The query can only reference the fields once they are on the Risk type.
  depends_on = [azuredevops_workitemtrackingprocess_field.risk]

  project_id = azuredevops_project.sterlingline.id
  name       = "Open risks by score"
  area       = "Shared Queries"
  wiql       = <<-WIQL
    SELECT [System.Id], [System.Title], [Custom.RiskScore], [Custom.Treatment], [System.AssignedTo], [Custom.ReviewDate]
    FROM WorkItems
    WHERE [System.TeamProject] = @project
      AND [System.WorkItemType] = 'Risk'
      AND [System.State] <> 'Closed'
    ORDER BY [Custom.RiskScore] DESC
  WIQL
}

# The "Risk register" dashboard is created by hand: the dashboard API needs a
# token scope beyond Work Items, and widgets cannot be managed by the provider
# anyway. Recorded as a manual item in ADR-0001.

import {
  to = azuredevops_workitemtrackingprocess_process.sterlingline_agile
  id = var.boards_process_id
}

variable "boards_process_id" {
  description = "ID of the SterlingLine Agile process (see the Phase 0 guide, Step 7.1)"
  type        = string
  validation {
    condition     = can(regex("^[0-9a-f-]{36}$", var.boards_process_id))
    error_message = "Must be the process ID, a 36-character GUID."
  }
}
