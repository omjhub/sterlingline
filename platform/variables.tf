variable "github_owner" {
  description = "GitHub account that owns the repository."
  type        = string
  default     = "omjhub"
}

variable "repository_name" {
  description = "GitHub repository name."
  type        = string
  default     = "sterlingline"
}

variable "azdo_project_name" {
  description = "Azure DevOps project that holds Boards and Pipelines."
  type        = string
  default     = "sterlingline"
}

variable "azdo_process_name" {
  description = "Inherited work item process used by the project."
  type        = string
  default     = "SterlingLine Agile"
}

variable "agent_pool_name" {
  description = "Self-hosted agent pool (organisation level) used by all pipelines."
  type        = string
  default     = "sterlingline-lab"
}

variable "github_service_connection_name" {
  description = "Name of the GitHub App service connection created when the Azure Pipelines app was installed. It cannot be created by code."
  type        = string
  default     = "omjhub"
}

variable "required_approvals" {
  description = "Approving reviews required on pull requests to main. 0 while one engineer works alone (GitHub does not let authors approve their own pull requests); raise to 1 when a second engineer joins. See risk R07."
  type        = number
  default     = 0
}

variable "required_checks" {
  description = "Status checks that must pass before merging to main. Empty for the first apply, because GitHub must see a check run before it can be required. integration_id is the GitHub App ID that must post the check."
  type = list(object({
    context        = string
    integration_id = number
  }))
  default = []
}

variable "subscription_id" {
  description = "Azure subscription for the pipeline identities (Subscription 1). Set by scripts/platform.sh from the Azure CLI session."
  type        = string
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.subscription_id))
    error_message = "Must be a subscription ID (GUID)."
  }
}
