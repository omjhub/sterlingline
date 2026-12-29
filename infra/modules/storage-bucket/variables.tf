variable "name" {
  description = "Storage account name: globally unique, 3 to 24 lowercase letters and digits."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.name))
    error_message = "name: 3 to 24 lowercase letters and digits."
  }
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "container_name" {
  description = "The blob container (bucket) name."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{1,61}[a-z0-9])$", var.container_name))
    error_message = "container_name: 3 to 63 lowercase letters, digits or hyphens."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "key_vault_id" {
  description = "Key Vault that holds this bucket's customer-managed key (SR-28)."
  type        = string
}

variable "key_type" {
  description = "RSA-HSM (key never leaves the HSM) by default; RSA allowed in dev to save cost."
  type        = string
  default     = "RSA-HSM"
  validation {
    condition     = contains(["RSA", "RSA-HSM"], var.key_type)
    error_message = "key_type must be RSA or RSA-HSM."
  }
}

variable "log_analytics_workspace_id" {
  description = "Where every read, write and delete of a blob is logged."
  type        = string
}

variable "private_endpoint_enabled" {
  description = "Create the private endpoint. Billed hourly; dev can switch it off once evidence is captured."
  type        = bool
  default     = true
}

variable "private_endpoint_subnet_id" {
  description = "The landing zone's private-endpoints subnet."
  type        = string
}

variable "private_dns_zone_id" {
  description = "ID of the privatelink.blob.core.windows.net zone."
  type        = string
}

variable "delete_after_days" {
  description = "Blobs are deleted this many days after their last change. KYC: 5 years after the relationship ends (MLR 2017 reg 40), plus a margin."
  type        = number
  default     = 2190
  validation {
    condition     = var.delete_after_days >= 1825
    error_message = "KYC records must be kept at least 5 years (1825 days)."
  }
}

variable "delete_lock_enabled" {
  description = "Put a CanNotDelete lock on the account. Off only in dev, which is torn down."
  type        = bool
  default     = true
}
