# SterlingLine Semgrep rules

Custom rules written from the Phase 1 manual code review. They catch mistakes generic rulesets miss because they encode SterlingLine's own requirements.

| Rule | Catches | Requirement |
|---|---|---|
| `sterlingline-api-route-without-auth` | An `/api/v1` route with no `Depends(require_caller)` | SR-01, SR-09 |
| `sterlingline-innerhtml-from-data` | `innerHTML` assigned from runtime data | SR-02 |
| `sterlingline-payee-check-result-ignored` | `confirm_payee()` called with its result thrown away | CR-10 |

Run: `semgrep scan --metrics=off --config tools/semgrep/sterlingline-rules.yml services/`

Test: `semgrep --test` needs each rule file next to test files with the same base name, so
copy them into one folder first:

```
t=$(mktemp -d) && cp tools/semgrep/sterlingline-rules.yml tools/semgrep/tests/* "$t"/ && semgrep --test --metrics=off "$t"
```

`tests/sterlingline-rules.py` and `tests/sterlingline-rules.js` mark lines with `ruleid:` (must
match) and `ok:` (must not).

In the pipeline (`sterlingline-ci`, job "Secrets and SAST") the tests run first, then the
scan blocks the pull request on any finding. The CR-10 rule is reported but not blocking
until CR-10 is fixed; it becomes blocking when its exclusion is removed from
`azure-pipelines/ci.yml`.

Note: this rule is written for JavaScript, so it only scans `.js` files, not the script inside `index.html` (until then, the registry rule `r/html.security.audit.insecure-document-method` covers it). The dashboard script moves to its own `app.js` in Phase 1 Step 3 (the CSP needs that anyway), and from then on this rule scans it.
