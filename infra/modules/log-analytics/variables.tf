variable "name" {
  description = "Workspace name suffix (for example sterlingline-dev)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]{3,40}$", var.name))
    error_message = "name: 3 to 40 lowercase letters, digits or hyphens."
  }
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "retention_in_days" {
  description = "How long logs are kept. 30 days is included in the price; security logs for prod are 90."
  type        = number
  default     = 30
  validation {
    condition     = var.retention_in_days >= 30 && var.retention_in_days <= 730
    error_message = "retention_in_days must be between 30 and 730."
  }
}

variable "daily_quota_gb" {
  description = "Hard daily ingestion cap in GB, so a noisy source cannot run up a bill. -1 means no cap."
  type        = number
  default     = 0.5
}

variable "tags" {
  type    = map(string)
  default = {}
}
