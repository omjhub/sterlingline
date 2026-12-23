# Non-secret settings for the platform stack. Secrets never go in this file.

github_service_connection_name = "github.com_omjhub"

required_approvals = 0

# Filled in at Step 2.6, after the first CI run, with the check name and the
# Azure Pipelines GitHub App ID read from GitHub.
required_checks = [
  { context = "sterlingline-ci", integration_id = 12345 }
]
