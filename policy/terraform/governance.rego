# METADATA
# title: Governance
# description: Where resources live and who answers for them.
package terraform.governance

import data.terraform.lib

uk_regions := {"uksouth", "ukwest"}

required_tags := {"owner", "environment", "data-class"}

# SL-007: UK regions only (UK GDPR data residency, sponsor bank requirement).
deny contains msg if {
	some rc in lib.all_resources
	location := lib.attr(rc, "location", null)
	is_string(location)
	not lower(replace(location, " ", "")) in uk_regions
	msg := sprintf("SL-007 %s: location '%s' is outside the UK. Use uksouth or ukwest.", [rc.address, location])
}

# SL-008: every taggable resource names its owner, environment and data class, so an
# alert can be routed to a person and the data handled by its class.
deny contains msg if {
	some rc in lib.all_resources
	"tags" in object.keys(rc.change.after)
	tags := tag_map(rc.change.after.tags)
	missing := {t | some t in required_tags; object.get(tags, t, "") == ""}
	count(missing) > 0
	msg := sprintf("SL-008 %s: missing tags %v. Every resource needs owner, environment and data-class.", [rc.address, sort(missing)])
}

tag_map(t) := t if is_object(t)

tag_map(t) := {} if not is_object(t)
