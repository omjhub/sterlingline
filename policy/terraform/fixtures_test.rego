# Plan fragments shaped like `terraform show -json` output, for the policy tests.
# `secure_*` match the real dev environment; each test changes one setting.
package terraform.fixtures_test

tags := {"owner": "omajuwa-okotie", "environment": "dev", "data-class": "kyc-dummy", "project": "sterlingline"}

secure_storage_account := {
	"address": "module.kyc_bucket.azurerm_storage_account.this",
	"mode": "managed",
	"type": "azurerm_storage_account",
	"change": {
		"actions": ["no-op"],
		"after": {
			"name": "stslkycdevdf06a3",
			"location": "uksouth",
			"allow_nested_items_to_be_public": false,
			"shared_access_key_enabled": false,
			"min_tls_version": "TLS1_2",
			"public_network_access": "Disabled",
			"blob_properties": [{"versioning_enabled": true}],
			"customer_managed_key": [{"key_vault_key_id": "https://kv-sl-dev-df06a3.vault.azure.net/keys/cmk-stslkycdevdf06a3"}],
			"tags": tags,
		},
	},
}

secure_container := {
	"address": "module.kyc_bucket.azurerm_storage_container.this",
	"mode": "managed",
	"type": "azurerm_storage_container",
	"change": {"actions": ["no-op"], "after": {"name": "kyc-documents", "container_access_type": "private"}},
}

secure_key_vault := {
	"address": "module.key_vault.azurerm_key_vault.this",
	"mode": "managed",
	"type": "azurerm_key_vault",
	"change": {
		"actions": ["no-op"],
		"after": {
			"location": "uksouth",
			"purge_protection_enabled": true,
			"public_network_access_enabled": true,
			"network_acls": [{"default_action": "Deny", "bypass": "AzureServices", "ip_rules": ["203.0.113.10"]}],
			"tags": tags,
		},
	},
}

# Replace one key of a resource's planned values. (object.union merges nested objects,
# so the old key is removed first.)
with_after(rc, key, value) := object.union(object.remove(rc, ["change"]), {"change": {
	"actions": rc.change.actions,
	"after": object.union(object.remove(rc.change.after, [key]), {key: value}),
}})

# Remove one key of a resource's planned values (Terraform cannot show it until apply).
without_after(rc, key) := object.union(object.remove(rc, ["change"]), {"change": {"actions": rc.change.actions, "after": object.remove(rc.change.after, [key])}})

plan(resources) := {"format_version": "1.2", "resource_changes": resources}
