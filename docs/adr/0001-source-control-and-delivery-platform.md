# ADR-0001: GitHub as source of truth, Azure Boards and Azure Pipelines for delivery, platform managed as code

Status: Accepted
Date: 2026-12-17
Supersedes: the first Phase 0 setup (Azure Repos as source, one-way mirror to GitHub), built and retired on 2026-12-16/17.

## Context
The client requires Azure DevOps for work tracking and delivery. The engagement must
also be publicly visible. The first setup kept code in Azure Repos and mirrored it to
GitHub. Building it showed three problems:

- Two copies of the code, one of them a copy that needs a long-lived write token.
- Branch policies, pipeline permissions and settings were configured by clicking, so they
  were not reviewable, repeatable or recoverable.
- Azure Repos does not enforce commit signatures; a custom pipeline had to do it.

Microsoft's own direction (Azure DevOps blog, May 2025 to June 2026) is to keep code in
GitHub while continuing to use Azure Boards and Azure Pipelines, connected through the
Azure Pipelines and Azure Boards GitHub apps.

## Options considered
1. Azure Repos as source, one-way mirror to GitHub (the first setup).
2. Everything in GitHub (GitHub Actions and Projects). Does not meet the client's
   requirement for Azure DevOps.
3. GitHub as source; Azure Pipelines (GitHub App) for CI/CD; Azure Boards (AB# links)
   for work tracking; all settings in Terraform.

## Decision
Option 3.

- Code, pull requests and branch rules live on GitHub. A repository ruleset on `main`
  requires a pull request, squash merge only, linear history, verified signatures,
  resolved conversations and (from Step 2.6) the `sterlingline-ci` check posted by the
  Azure Pipelines app. There are no bypass actors.
- Azure Pipelines runs `sterlingline-ci` on the self-hosted `sterlingline-lab` agent.
  Builds of pull requests from forks are disabled, so outside code never runs on the agent.
- The CI governance job checks that every commit in a pull request is signed by a key in
  `.azuredevops/allowed_signers` (read from `main`, never from the pull request) and that
  the change references an Azure Boards work item (AB#id).
- The GitHub repository, its ruleset and security settings, the Azure DevOps project,
  its pipeline settings, the pipeline definition and its resource authorisations are
  defined in Terraform in `platform/` and changed only by pull request, then `terraform plan`
  and `terraform apply`.

## What cannot be code (bootstrap, done once and recorded)
- Creating the Azure DevOps organisation and the self-hosted agent pool and agent.
- Installing the Azure Pipelines and Azure Boards GitHub apps (a person must consent).
  The provider documents that a GitHub App service connection cannot be created by code;
  it is read with a data source.
- Switching off Azure Repos and Test Plans for the project (Project settings, Overview,
  Azure DevOps services). The provider sets these through the Feature Management API,
  which needs vso.features scopes that a custom-scoped PAT cannot be given; a
  full-access PAT was rejected as too broad.
- Creating the short-lived Azure DevOps PAT and the HCP Terraform token used by Terraform,
  and the HCP Terraform organisation and workspace that hold the state.

## Consequences
- One source of truth; the mirror pipeline and its GitHub token are removed.
- Every platform change is reviewed and repeatable; drift shows up in `terraform plan`.
- Terraform was chosen over OpenTofu because it is what most job specifications and client
  teams name. The code is the same language and providers, so it also runs on OpenTofu.
- State is stored in HCP Terraform (free tier, up to 500 managed resources): encrypted at
  rest, locked during runs, every version kept. The workspace runs in Local execution mode
  in Phase 0. Phase 1 moves to remote runs triggered by pull requests and replaces the PAT
  with a service principal using workload identity federation.
- Solo working: GitHub does not let authors approve their own pull requests, so required
  approvals are 0 until a second engineer joins (risk R07). The pull request, CI check and
  signature rules still apply to every change.
- Developer commits must be verified by GitHub (signing key uploaded, commit email is the
  account's ID-based no-reply address), or squash merges are blocked.
- Azure Repos is switched off for the project. The SSH key set up for it is removed.

## Evidence
Screenshots 06 to 08, 19, 20, 22 and 23 in `docs/evidence/phase-0/`.
