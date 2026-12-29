package terraform.governance_test

import data.terraform.fixtures_test as f
import data.terraform.governance

test_uk_resources_pass if {
	count(governance.deny) == 0 with input as f.plan([f.secure_storage_account, f.secure_key_vault, f.secure_container])
}

test_us_region_denied if {
	some msg in governance.deny with input as f.plan([f.with_after(f.secure_key_vault, "location", "eastus")])
	startswith(msg, "SL-007")
}

test_display_name_region_allowed if {
	count(governance.deny) == 0 with input as f.plan([f.with_after(f.secure_key_vault, "location", "UK West")])
}

test_missing_owner_tag_denied if {
	some msg in governance.deny with input as f.plan([f.with_after(f.secure_key_vault, "tags", object.remove(f.tags, ["owner"]))])
	startswith(msg, "SL-008")
	contains(msg, "owner")
}

test_empty_data_class_denied if {
	some msg in governance.deny with input as f.plan([f.with_after(f.secure_key_vault, "tags", object.union(f.tags, {"data-class": ""}))])
	contains(msg, "data-class")
}

test_no_tags_denied if {
	some msg in governance.deny with input as f.plan([f.with_after(f.secure_key_vault, "tags", null)])
	startswith(msg, "SL-008")
}

# Resources that cannot carry tags (a container) are not asked for them.
test_untaggable_resource_ignored if {
	count(governance.deny) == 0 with input as f.plan([f.secure_container])
}
