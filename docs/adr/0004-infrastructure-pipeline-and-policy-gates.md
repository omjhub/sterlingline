# ADR-0004: Infrastructure pipeline, pipeline identities and policy gates

| | |
|---|---|
| Status | Accepted |
| Date | 2026-12-29 |
| Deciders | Omajuwa Okotie (OO) |
| Work items | AB#34 (Phase 1), AB#23 (risk R06) |

## Context

Until Step 8, Terraform ran only from the engineer's Mac. Nothing stopped an unreviewed
apply, an insecure change reached `main` if the author missed it, and drift from changes
made in the portal went unseen (SR-18). Incident 2 (a public KYC bucket) shows the cost.

## Decision

1. **`sterlingline-infra` gates every pull request.** It runs `terraform fmt`, `validate`,
   TFLint, Checkov and `opa test`, then plans dev, staging, prod and dr and checks each
   plan with Conftest against `policy/terraform` (SL-001 to SL-010). Its check is required
   by the `protect-main` ruleset. Pull requests that change nothing under `infra/` or
   `policy/` skip the heavy jobs and pass in seconds, so the required check never blocks
   unrelated work.
2. **Applies happen only from `main`, after approval, from the saved plan.** The apply
   stage applies the exact plan file produced (and policy-checked) earlier in the same run.
   The `sterlingline-dev` environment requires an approval and allows `main` only; the
   apply service connection has the same branch check. A stale plan is refused.
3. **No pipeline secret: workload identity federation with managed identities.** One
   read-only identity per environment for plans, and one apply identity per applied
   environment (dev only in the lab, ADR-0003). Each trusts exactly one service
   connection. Plan identities read only their own state blob (Azure ABAC condition on
   the blob path) and plan with `-lock=false`. The apply identity may change only its own
   resource group, and may grant only the two roles that environment's code uses.
4. **Nightly drift check.** `sterlingline-drift` plans dev at 19:00 UTC with the read-only
   identity. Any difference fails the run and opens (or comments on) one Azure Boards issue
   titled "Drift detected in dev", using the run's own project-scoped token.
5. **Pinned, verified tools.** The agent downloads Terraform, TFLint and its ruleset,
   Conftest, OPA and Gitleaks at fixed versions and checks each against a SHA-256 kept in
   `tools/ci/install-tools.sh`; Checkov and Semgrep are installed with `pip
   --require-hashes`. A changed upstream file fails the job instead of running.
6. **The plan is shown in the run summary, not posted on the pull request.** Posting it as
   a GitHub comment needs a GitHub token with write access to pull requests stored in Azure
   DevOps, which a malicious pull request's plan job could try to use. The run summary
   (Extensions tab), linked from the GitHub check, gives the reviewer the same plan with no
   extra credential.

## Alternatives considered

- **One identity with Contributor for everything:** simplest, but any pull request's plan
  job could then change or delete the estate. Rejected.
- **Entra app registrations with client secrets:** a secret to store, rotate and leak.
  Rejected for federation.
- **Applying from pull requests (apply-before-merge):** fast feedback, but `main` would no
  longer describe what is deployed. Rejected.
- **Terraform tasks from the Marketplace extension:** an extra third-party extension with
  organisation-wide rights. Plain scripts inside `AzureCLI@2` do the same.

## Consequences

- The Mac and the build agent share one public IP, which is on the state and Key Vault
  firewalls. When the agent moves into Azure, private endpoints replace the allow list.
- Plan artifacts for dev are kept with the run; they contain resource attributes but no
  secret values in this estate. Revisit before any environment holds secrets in state.
- While one engineer works alone, the requester may approve the dev apply (risk R07).
- The agent runs in a VM on a laptop, so scheduled jobs run only while it is awake. A run
  at 05:00 UTC failed with "We stopped hearing from agent" because the Mac was asleep; the
  drift check now runs at 19:00 UTC. An always-on or Azure-hosted agent removes this.
- `platform/` itself still runs from the Mac with a 7-day PAT. Moving it into a pipeline
  needs an Azure DevOps service principal with organisation rights; planned for Phase 2.
- Lock files must hold provider hashes for every platform that runs Terraform: darwin_arm64
  (Mac), linux_arm64 (lab agent) and linux_amd64 (future hosted agents).
