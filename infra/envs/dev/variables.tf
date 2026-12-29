variable "subscription_id" {
  description = "Subscription 1. Set by scripts/infra.sh."
  type        = string
}

variable "allowed_ips" {
  description = "Public IPv4 of the lab network (the Mac and the build agent share it), allowed through the Key Vault firewall. Set by scripts/infra.sh and tools/ci/terraform-env.sh."
  type        = list(string)
}

variable "kyc_private_endpoint_enabled" {
  description = "Run the KYC bucket's private endpoint (about 1p an hour). Off unless a session needs it."
  type        = bool
  default     = false
}

variable "key_vault_administrator_object_ids" {
  description = "Entra object IDs of the people given Key Vault Administrator. Written once to terraform.tfvars; never the identity that happens to run Terraform, so a pipeline run and a local run plan the same thing."
  type        = list(string)
  validation {
    condition     = alltrue([for id in var.key_vault_administrator_object_ids : can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", id))])
    error_message = "Each entry must be an Entra object ID (a lowercase GUID)."
  }
}
