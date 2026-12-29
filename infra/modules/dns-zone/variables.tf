variable "resource_group_name" {
  type = string
}

variable "zones" {
  description = "Private DNS zones to create, for example privatelink.blob.core.windows.net."
  type        = list(string)
  validation {
    condition     = length(var.zones) > 0 && alltrue([for z in var.zones : can(regex("^[a-z0-9.-]+$", z))])
    error_message = "zones must be a non-empty list of DNS names."
  }
}

variable "vnet_ids" {
  description = "Virtual networks that resolve these zones, by a short name used in the link name."
  type        = map(string)
}

variable "tags" {
  type    = map(string)
  default = {}
}
