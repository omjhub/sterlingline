#!/usr/bin/env bash
# Decides whether this run must lint, scan, plan and (on main) apply the infrastructure.
# Sets the output variable `infra` to true or false for later jobs and stages.
#
# Every pull request runs sterlingline-infra, because GitHub requires its check on every
# pull request. When nothing under infra/ or policy/ (or the pipeline itself) changed,
# the heavy jobs are skipped and the check passes in seconds.
set -euo pipefail

pattern='^(infra/|policy/|tools/ci/|tools/slsec/|azure-pipelines/infra\.yml$)'

case "${BUILD_REASON:-Manual}" in
  PullRequest)
    # The agent checks out a test merge commit: parent 1 is main.
    range="HEAD^1 HEAD" ;;
  IndividualCI|BatchedCI)
    # Squash merges put one commit on main per pull request.
    range="HEAD~1 HEAD" ;;
  *)
    # Manual or scheduled runs always do the full work.
    echo "Run reason ${BUILD_REASON:-Manual}: full run."
    echo "##vso[task.setvariable variable=infra;isOutput=true]true"
    exit 0 ;;
esac

# shellcheck disable=SC2086
changed="$(git diff --name-only $range)"
echo "Files changed:"
echo "${changed:-(none)}"

if grep -Eq "$pattern" <<<"$changed"; then
  echo "Infrastructure or policy changed: full run."
  echo "##vso[task.setvariable variable=infra;isOutput=true]true"
else
  echo "No infrastructure or policy change: lint, plan and apply are skipped."
  echo "##vso[task.setvariable variable=infra;isOutput=true]false"
fi
