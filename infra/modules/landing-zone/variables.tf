variable "name" {
  description = "Environment name, used in every resource name (for example sterlingline-dev)."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]{3,40}$", var.name))
    error_message = "name: 3 to 40 lowercase letters, digits or hyphens."
  }
}

variable "location" {
  description = "Azure region. SterlingLine keeps data in the UK."
  type        = string
  validation {
    condition     = contains(["uksouth", "ukwest"], var.location)
    error_message = "location must be uksouth or ukwest."
  }
}

variable "address_space" {
  description = "The virtual network's /16, unique per environment so networks can be peered later."
  type        = string
  validation {
    condition     = can(cidrhost(var.address_space, 0)) && endswith(var.address_space, "/16")
    error_message = "address_space must be a valid /16, for example 10.10.0.0/16."
  }
}

variable "tags" {
  description = "Tags on every resource."
  type        = map(string)
  default     = {}
}
