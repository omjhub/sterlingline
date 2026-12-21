# ---------------------------------------------------------------------------
# Source of truth: the GitHub repository and the rules that protect main.
# ---------------------------------------------------------------------------

resource "github_repository" "sterlingline" {
  name        = var.repository_name
  description = "SterlingLine secure payments platform: DevSecOps engagement (Azure Pipelines, Azure Boards, GitHub)."
  visibility  = "public"

  # Work is tracked in Azure Boards, so GitHub Issues, Projects and Wiki are
  # switched off to keep one place for work items.
  has_issues   = false
  has_projects = false
  has_wiki     = false

  # One merge method: squash. Every change lands on main as one commit,
  # titled from the pull request and signed by GitHub.
  allow_merge_commit          = false
  allow_rebase_merge          = false
  allow_squash_merge          = true
  squash_merge_commit_title   = "PR_TITLE"
  squash_merge_commit_message = "PR_BODY"
  delete_branch_on_merge      = true
  allow_update_branch         = true

  security_and_analysis {
    secret_scanning {
      status = "enabled"
    }
    secret_scanning_push_protection {
      status = "enabled"
    }
  }

  archive_on_destroy = true

  lifecycle {
    prevent_destroy = true
  }
}

resource "github_repository_vulnerability_alerts" "sterlingline" {
  repository = github_repository.sterlingline.name
  enabled    = true
}

# GitHub Actions is not used: CI/CD runs in Azure Pipelines. Turning it off
# removes a second, unreviewed way to run code from this repository.
resource "github_actions_repository_permissions" "sterlingline" {
  repository = github_repository.sterlingline.name
  enabled    = false
}

resource "github_repository_ruleset" "main" {
  name        = "protect-main"
  repository  = github_repository.sterlingline.name
  target      = "branch"
  enforcement = "active"

  # No bypass actors: the rules apply to the repository owner too. Changing
  # this ruleset is itself a reviewed change to this file.

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH"]
      exclude = []
    }
  }

  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = true
    required_signatures     = true

    pull_request {
      required_approving_review_count   = var.required_approvals
      dismiss_stale_reviews_on_push     = true
      required_review_thread_resolution = true
      allowed_merge_methods             = ["squash"]
    }

    dynamic "required_status_checks" {
      for_each = length(var.required_checks) > 0 ? [1] : []
      content {
        strict_required_status_checks_policy = true

        dynamic "required_check" {
          for_each = var.required_checks
          content {
            context        = required_check.value.context
            integration_id = required_check.value.integration_id
          }
        }
      }
    }
  }
}
