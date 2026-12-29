# METADATA
# title: Storage accounts
# description: >-
#   Incident 2 as rules: storage for personal data is private, reachable only with
#   Entra ID, versioned, and encrypted with a key SterlingLine controls (SR-28).
package terraform.storage

import data.terraform.lib

# SL-001: no anonymous read access, at the account or at the container.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	lib.attr(rc, "allow_nested_items_to_be_public", true) != false
	msg := sprintf("SL-001 %s: public blob access is allowed. Set allow_nested_items_to_be_public = false (SR-28, incident 2).", [rc.address])
}

deny contains msg if {
	some rc in lib.resources("azurerm_storage_container")
	access := lib.attr(rc, "container_access_type", "unknown")
	access != "private"
	msg := sprintf("SL-001 %s: container access is '%s', so anyone with a file's URL can read it. Set container_access_type = \"private\" (SR-28, incident 2).", [rc.address, access])
}

# SL-002: account keys and SAS off; Entra ID only.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	lib.attr(rc, "shared_access_key_enabled", true) != false
	msg := sprintf("SL-002 %s: account keys are enabled, so one leaked key opens every blob. Set shared_access_key_enabled = false (SR-28).", [rc.address])
}

# SL-003: TLS 1.2 or newer.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	tls := lib.attr(rc, "min_tls_version", "unknown")
	not tls in {"TLS1_2", "TLS1_3"}
	msg := sprintf("SL-003 %s: minimum TLS version is %s. Set min_tls_version = \"TLS1_2\" (SR-08).", [rc.address, tls])
}

# SL-004: blob versioning on, so an overwrite or a ransomware encryption can be undone.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	object.get(lib.block(rc, "blob_properties"), "versioning_enabled", false) != true
	msg := sprintf("SL-004 %s: blob versioning is off. Add blob_properties { versioning_enabled = true } (SR-28).", [rc.address])
}

# SL-009: KYC storage is encrypted with a customer-managed key.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	lib.holds_kyc(rc)
	not lib.has_block(rc, "customer_managed_key")
	msg := sprintf("SL-009 %s: KYC storage has no customer-managed key. Add customer_managed_key with a Key Vault key (SR-28).", [rc.address])
}

# SL-010: KYC storage cannot be reached from the internet at all.
deny contains msg if {
	some rc in lib.resources("azurerm_storage_account")
	lib.holds_kyc(rc)
	lib.attr(rc, "public_network_access", "unknown") != "Disabled"
	msg := sprintf("SL-010 %s: KYC storage is reachable from the internet. Set public_network_access = \"Disabled\" and use the private endpoint (SR-28).", [rc.address])
}
