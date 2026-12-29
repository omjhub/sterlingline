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
