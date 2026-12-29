variable "enabled" {
  description = "Create the cluster. False in the lab's applied environment (dev) to control cost; see ADR-0003."
  type        = bool
  default     = false
}

variable "name" {
  description = "Cluster name suffix (for example sterlingline-staging)."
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

variable "tenant_id" {
  type = string
}

variable "subnet_id" {
  description = "The landing zone's workloads subnet. Nodes get private IPs only."
  type        = string
}

variable "log_analytics_workspace_id" {
  type = string
}

variable "admin_group_object_ids" {
  description = "Entra groups given cluster-admin through Azure RBAC. No local accounts exist."
  type        = list(string)
  default     = []
}

variable "sku_tier" {
  description = "Free for non-production; Standard (financially backed API server SLA) for prod and dr."
  type        = string
  default     = "Free"
  validation {
    condition     = contains(["Free", "Standard"], var.sku_tier)
    error_message = "sku_tier must be Free or Standard."
  }
}

variable "node_vm_size" {
  description = "Must have a local temp disk of at least 64 GB for the ephemeral OS disk (the \"d\" sizes)."
  type        = string
  default     = "Standard_D4ds_v5"
}

variable "node_min_count" {
  type    = number
  default = 1
}

variable "node_max_count" {
  type    = number
  default = 3
  validation {
    condition     = var.node_max_count >= 1 && var.node_max_count <= 20
    error_message = "node_max_count must be 1 to 20."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}
