# Subscription-level guard rails that existed before Terraform: brought in with
# `import`, not recreated (see ADR-0003).

# The GBP 20 monthly budget, created by hand in the portal before any Terraform ran
# (Phase 1 "Before you start"), imported here so it is now reviewed as code.
import {
  to = azurerm_consumption_budget_subscription.monthly
  id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Consumption/budgets/sterlingline-monthly-20"
}

resource "azurerm_consumption_budget_subscription" "monthly" {
  name            = "sterlingline-monthly-20"
  subscription_id = "/subscriptions/${var.subscription_id}"
  amount          = 20
  time_grain      = "Monthly"

  time_period {
    start_date = "2026-12-01T00:00:00Z"
    end_date   = "2027-12-31T00:00:00Z"
  }

  dynamic "notification" {
    for_each = {
      actual-50      = { threshold = 50, type = "Actual" }
      actual-80      = { threshold = 80, type = "Actual" }
      actual-100     = { threshold = 100, type = "Actual" }
      forecasted-100 = { threshold = 100, type = "Forecasted" }
    }
    content {
      enabled        = true
      threshold      = notification.value.threshold
      threshold_type = notification.value.type
      operator       = "GreaterThan"
      contact_emails = [var.budget_contact_email]
    }
  }

  # A budget warns; it does not stop spending. The cost controls are in ADR-0003.
}

# Import drill: a resource group created by hand in the portal, then taught to
# Terraform with `import` so that the plan shows no changes.
import {
  to = azurerm_resource_group.import_drill
  id = "/subscriptions/${var.subscription_id}/resourceGroups/rg-sterlingline-import-drill"
}

resource "azurerm_resource_group" "import_drill" {
  name     = "rg-sterlingline-import-drill"
  location = "uksouth"
  tags = {
    purpose = "import-drill"
  }
}
