# Vulnerabilities in pipeline tools

Dependabot scans the locked requirements of the pipeline's own tools
(`tools/ci/checkov-requirements.txt`, `tools/ci/semgrep-requirements.txt`). These packages
run on the build agent only, inside their own virtual environments, against this
repository's reviewed content. None of them is part of the SterlingLine services.

Triaged on 2027-01-02 (14 open alerts, 1 critical, 4 high, 9 moderate).

## Fixed

| Package | Was | Now | Advisories | How |
|---|---|---|---|---|
| asteval | 1.0.6 | 1.0.10 | CVE-2026-55244 and one more (2 alerts) | Forced past Checkov's exact pin in `tools/ci/checkov-overrides.txt` |
| mcp | 1.29.0 | 1.30.0 | CVE-2026-59951, -116684, -116685, -116686, -115563 (5 alerts, 1 high) | Forced past Semgrep's exact pin in `tools/ci/semgrep-overrides.txt` |

Both are patch or minor releases. Checked before merging: Checkov still gives the same
result on `infra/` (102 passed, 0 failed, 22 skipped), Semgrep's rule tests pass 3/3 and
its scan of `services/` is unchanged. The tools are installed with `pip --no-deps`, so the
locked file alone decides what is installed.

## Accepted, with a review date

| Package | Version | Advisories | Why no fix | Why the risk is low here | Review |
|---|---|---|---|---|---|
| orjson | 3.13.0 (latest) | CVE-2026-111182, -111186, -111189, -120506 (4 alerts, 1 critical, 2 high) | No fixed release exists | Checkov parses only files from this repository and Terraform plans it made itself; the agent holds no secrets, and pull requests from forks are disabled | 2027-02-01, or as soon as orjson releases a fix |
| ecdsa | 0.19.2 (latest) | CVE-2024-23342, Minerva timing attack (1 alert, high) | The maintainers will not fix it | The attack needs many signatures made with a secret key while timing them. Checkov signs nothing with it | 2027-04-01 |
| wcmatch | 8.5.2 | CVE-2026-132276, -141598, slow matching (2 alerts, moderate) | Semgrep 1.190.0 requires `wcmatch~=8.3`; fixes are in 11.2 and 13.0, major versions that could change which files Semgrep scans | The glob patterns come from this repository's own Semgrep configuration, so only a reviewed change could add a slow pattern | 2027-02-01, or on the next Semgrep release |

The accepted alerts are dismissed in Dependabot as "tolerable risk" with a comment that
points here. On each review date, regenerate the requirements (commands at the top of each
file) and re-open any alert whose reason no longer holds.
