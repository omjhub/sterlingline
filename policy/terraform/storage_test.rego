package terraform.storage_test

import data.terraform.fixtures_test as f
import data.terraform.storage

secure := f.plan([f.secure_storage_account, f.secure_container])

test_secure_kyc_bucket_passes if {
	count(storage.deny) == 0 with input as secure
}

# Incident 2 exactly: the client's bucket.
test_public_container_denied if {
	some msg in storage.deny with input as f.plan([f.secure_storage_account, f.with_after(f.secure_container, "container_access_type", "blob")])
	startswith(msg, "SL-001")
}

test_public_account_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "allow_nested_items_to_be_public", true)])
	startswith(msg, "SL-001")
}

test_unknown_public_setting_denied if {
	some msg in storage.deny with input as f.plan([f.without_after(f.secure_storage_account, "allow_nested_items_to_be_public")])
	startswith(msg, "SL-001")
}

test_shared_keys_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "shared_access_key_enabled", true)])
	startswith(msg, "SL-002")
}

test_tls_1_0_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "min_tls_version", "TLS1_0")])
	startswith(msg, "SL-003")
}

test_versioning_off_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "blob_properties", [{"versioning_enabled": false}])])
	startswith(msg, "SL-004")
}

test_no_blob_properties_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "blob_properties", [])])
	startswith(msg, "SL-004")
}

test_kyc_without_cmk_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "customer_managed_key", [])])
	startswith(msg, "SL-009")
}

test_kyc_public_network_denied if {
	some msg in storage.deny with input as f.plan([f.with_after(f.secure_storage_account, "public_network_access", "Enabled")])
	startswith(msg, "SL-010")
}

# The KYC-only rules do not apply to storage holding other data.
test_internal_storage_without_cmk_allowed if {
	internal := f.with_after(f.secure_storage_account, "tags", object.union(f.tags, {"data-class": "internal"}))
	no_cmk := f.with_after(internal, "customer_managed_key", [])
	count(storage.deny) == 0 with input as f.plan([no_cmk])
}

# A bucket being deleted is not checked.
test_deleted_public_container_ignored if {
	deleting := object.union(f.with_after(f.secure_container, "container_access_type", "blob"), {"change": {"actions": ["delete"], "after": null}})
	count(storage.deny) == 0 with input as f.plan([deleting])
}
