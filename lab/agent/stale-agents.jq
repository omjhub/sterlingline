# Input: Azure DevOps "list agents" answer (pools/{id}/agents?includeAssignedRequest=true).
# Output: one "<id> <name>" line for each finished ephemeral agent to remove.
# Arguments: $prefix (only our pods' agents), $now (epoch seconds), $min (minimum age).
# An agent is finished when it is offline, has no job assigned, and is older than $min
# (a pod that has just registered is briefly offline before its agent starts).
.value[]
| select(.name | startswith($prefix))
| select(.status == "offline")
| select(.assignedRequest == null)
| select(($now - (.createdOn | sub("\\.[0-9]+"; "") | fromdateiso8601)) >= $min)
| "\(.id) \(.name)"
