# slsec

SterlingLine's own security checks. Off-the-shelf scanners (Checkov, Conftest) cover common
mistakes; slsec covers rules only SterlingLine has, in about 300 lines of tested Python.

| Command | Rules | Where it runs |
|---|---|---|
| `slsec iac-check plan.json` | SLS-001 KYC storage not reachable anonymously or from the internet; SLS-002 KYC storage uses Entra ID only; SLS-003 every container in a KYC account is private; SLS-004 every taggable resource has a known `data-class` | `sterlingline-infra`, on each environment's plan, next to Conftest (blocking) |
| `slsec azure-rbac --subscription ID` | SLS-101 no person or group holds Owner, Contributor or User Access Administrator without a reviewed exception; SLS-102 exceptions are within their review date | `sterlingline-drift`, nightly, with the read-only dev identity (blocking) |

KYC storage is recognised by `data-class = "kyc"` or `"kyc-dummy"`. Known data classes:
public, internal, confidential, kyc, kyc-dummy. A value Terraform cannot show until apply
is treated as failing.

Exit codes: 0 no findings, 1 findings, 2 input could not be read. `--junit FILE` also writes
JUnit XML with one test case per rule, so the pipeline's Tests tab shows what passed.

## Use it on the Mac
```
cd tools/slsec
uv run slsec iac-check /tmp/dev-plan.json
uv run slsec azure-rbac --subscription "$(az account show --query id -o tsv)" --exceptions rbac-exceptions.toml
uv run pytest --cov
```
`azure-rbac` uses your `az login` session. Reader on the subscription is enough.

## Exceptions
`rbac-exceptions.toml` lists powerful roles that a person is allowed to hold, each with a
reason and a review date. An expired exception fails the check again (SLS-102), so it cannot
be forgotten.

## Dependencies
Exact versions in `pyproject.toml`; `uv.lock` has every package with its SHA-256 hash.
After changing a dependency:
```
cd tools/slsec && uv lock && \
  uv export --frozen --no-dev --no-emit-project --format requirements.txt -o requirements.txt && \
  uv export --frozen --all-groups --no-emit-project --format requirements.txt -o requirements-dev.txt
```
The pipelines install `requirements.txt` with `pip --require-hashes --no-deps` and run
`python -m slsec` with `src/` on the path, so nothing is built on the agent.
