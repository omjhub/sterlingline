variable "subscription_id" {
  description = "Subscription 1. Set by scripts/infra.sh."
  type        = string
}

variable "allowed_ips" {
  description = "This Mac's public IPv4, allowed through the Key Vault firewall. Set by scripts/infra.sh."
  type        = list(string)
}

variable "kyc_private_endpoint_enabled" {
  description = "Run the KYC bucket's private endpoint (about 1p an hour). Off unless a session needs it."
  type        = bool
  default     = false
}
