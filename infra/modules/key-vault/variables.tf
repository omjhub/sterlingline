variable "name" {
  description = "Key Vault name: globally unique, 3 to 24 characters."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,22}[a-z0-9]$", var.name))
    error_message = "name: 3 to 24 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "tenant_id" {
  type = string
}

variable "allowed_ips" {
  description = "Public IPv4 addresses allowed through the vault firewall (the engineer's Mac)."
  type        = list(string)
  default     = []
}

variable "administrator_object_ids" {
  description = "Entra object IDs given Key Vault Administrator (data plane) on this vault."
  type        = list(string)
  default     = []
}

variable "log_analytics_workspace_id" {
  description = "Where the vault's audit log (every read of every secret and key) is sent."
  type        = string
}

variable "soft_delete_retention_days" {
  description = "Days a deleted vault, key or secret can be recovered. Purge protection is always on."
  type        = number
  default     = 7
  validation {
    condition     = var.soft_delete_retention_days >= 7 && var.soft_delete_retention_days <= 90
    error_message = "soft_delete_retention_days must be 7 to 90."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}
