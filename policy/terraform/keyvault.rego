# METADATA
# title: Key Vault
# description: The vault that holds the KYC encryption key can be neither purged nor reached freely.
package terraform.keyvault

import data.terraform.lib

# SL-005: purge protection on, so a deleted vault or key (and the data it encrypts) can be recovered.
deny contains msg if {
	some rc in lib.resources("azurerm_key_vault")
	lib.attr(rc, "purge_protection_enabled", false) != true
	msg := sprintf("SL-005 %s: purge protection is off; deleting the vault would destroy the KYC key for good. Set purge_protection_enabled = true (SR-28).", [rc.address])
}

# SL-006: never open to the whole internet. Either public network access is off, or the
# firewall denies by default and lets in named addresses only.
deny contains msg if {
	some rc in lib.resources("azurerm_key_vault")
	lib.attr(rc, "public_network_access_enabled", true) != false
	object.get(lib.block(rc, "network_acls"), "default_action", "Allow") != "Deny"
	msg := sprintf("SL-006 %s: the vault accepts traffic from any address. Set public_network_access_enabled = false, or network_acls { default_action = \"Deny\" } with allowed IPs (SR-28).", [rc.address])
}
