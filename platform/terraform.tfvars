# Non-secret settings for the platform stack. Secrets never go in this file.

github_service_connection_name = "github.com_omjhub"

required_approvals = 0

# Filled in at Step 2.6, after the first CI run, with the check name and the
# Azure Pipelines GitHub App ID read from GitHub.
required_checks = [
  { context = "sterlingline-ci", integration_id = 9426 },
  { context = "sterlingline-infra", integration_id = 9426 }
]

boards_process_id = "f95d5d84-25cf-4013-9cd5-00972a018835"