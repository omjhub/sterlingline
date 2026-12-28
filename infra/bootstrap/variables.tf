variable "subscription_id" {
  description = "Subscription 1. Set by scripts/infra.sh from the Azure CLI, after it checks the name."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", var.subscription_id))
    error_message = "subscription_id must be a subscription GUID."
  }
}

variable "location" {
  description = "Azure region for all SterlingLine resources (UK data residency)."
  type        = string
  default     = "uksouth"

  validation {
    condition     = contains(["uksouth", "ukwest"], var.location)
    error_message = "SterlingLine keeps data in the UK: use uksouth or ukwest."
  }
}

variable "allowed_ips" {
  description = "Public IPv4 addresses allowed through the state storage firewall (the engineer's Mac and the lab agent). Set by scripts/infra.sh."
  type        = list(string)

  validation {
    condition     = length(var.allowed_ips) > 0 && alltrue([for ip in var.allowed_ips : can(regex("^(\\d{1,3}\\.){3}\\d{1,3}$", ip))])
    error_message = "allowed_ips must hold at least one public IPv4 address, without a /prefix."
  }
}

variable "budget_contact_email" {
  description = "Who receives the monthly budget alerts."
  type        = string
  default     = "omjtech001@gmail.com"
}

variable "tags" {
  description = "Tags on every resource."
  type        = map(string)
  default = {
    project    = "sterlingline"
    managed-by = "terraform"
    stack      = "bootstrap"
    owner      = "omajuwa-okotie"
  }
}
