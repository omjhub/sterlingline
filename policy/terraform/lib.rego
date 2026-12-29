# Helpers shared by every SterlingLine Terraform policy.
# Input: the JSON of a saved plan, from `terraform show -json plan.tfplan`.
package terraform.lib

# Resources of one type that will exist after the plan: created, updated, replaced or
# unchanged. Deleted resources and data sources are ignored.
resources(type) := [rc |
	some rc in all_resources
	rc.type == type
]

# Every managed resource that will exist, whatever its type.
all_resources := [rc |
	some rc in input.resource_changes
	rc.mode == "managed"
	rc.change.actions != ["delete"]
]

# A planned attribute, or `fallback` when it is missing or not known until apply.
# Policies pass a failing fallback, so a value Terraform cannot show is treated as unsafe.
attr(rc, name, fallback) := object.get(rc.change.after, name, fallback)

# The first element of a nested block (plans show blocks as lists), or {} if absent.
block(rc, name) := rc.change.after[name][0] if {
	is_array(rc.change.after[name])
	count(rc.change.after[name]) > 0
}

block(rc, name) := {} if not has_block(rc, name)

has_block(rc, name) if {
	is_array(rc.change.after[name])
	count(rc.change.after[name]) > 0
}

# Storage that holds KYC documents, known by its data-class tag (kyc or kyc-dummy).
holds_kyc(rc) if startswith(object.get(rc.change.after, ["tags", "data-class"], ""), "kyc")
