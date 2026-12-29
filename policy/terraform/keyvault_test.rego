package terraform.keyvault_test

import data.terraform.fixtures_test as f
import data.terraform.keyvault

test_secure_vault_passes if {
	count(keyvault.deny) == 0 with input as f.plan([f.secure_key_vault])
}

test_purge_protection_off_denied if {
	some msg in keyvault.deny with input as f.plan([f.with_after(f.secure_key_vault, "purge_protection_enabled", false)])
	startswith(msg, "SL-005")
}

test_open_firewall_denied if {
	open := f.with_after(f.secure_key_vault, "network_acls", [{"default_action": "Allow", "bypass": "AzureServices", "ip_rules": []}])
	some msg in keyvault.deny with input as f.plan([open])
	startswith(msg, "SL-006")
}

test_no_firewall_denied if {
	some msg in keyvault.deny with input as f.plan([f.with_after(f.secure_key_vault, "network_acls", [])])
	startswith(msg, "SL-006")
}

test_private_vault_without_firewall_allowed if {
	private := f.with_after(f.with_after(f.secure_key_vault, "public_network_access_enabled", false), "network_acls", [])
	count(keyvault.deny) == 0 with input as f.plan([private])
}
