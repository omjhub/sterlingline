variable "name" {
  description = "Namespace name (for example payments)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", var.name))
    error_message = "name must be a valid Kubernetes namespace name."
  }
}

variable "team" {
  description = "Owning team, recorded as a label."
  type        = string
}

variable "cpu_limit" {
  description = "Total CPU limit for the namespace."
  type        = string
  default     = "4"
}

variable "memory_limit" {
  description = "Total memory limit for the namespace."
  type        = string
  default     = "8Gi"
}
