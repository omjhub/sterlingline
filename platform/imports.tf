# Resources that already exist and are brought under management.
# `terraform plan` shows "will be imported" for each; nothing is recreated.
# These blocks can stay: once imported, they do nothing.

import {
  to = github_repository.sterlingline
  id = "sterlingline"
}

import {
  to = azuredevops_project.sterlingline
  id = "sterlingline"
}
