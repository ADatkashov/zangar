#!/usr/bin/env bash
# ACTIONS_RUNNER_HOOK_JOB_STARTED: allow-list of what may execute here. A non-zero exit fails the job before any step.
# Second line of defence only; the first is that no workflow of this public repository targets self-hosted runners.
set -euo pipefail
deny() { echo "::error::this runner refuses the job: $*"; exit 1; }
[ -n "${RUNNER_REPOSITORY:-}" ] || deny "RUNNER_REPOSITORY is not set"
[ "${GITHUB_REPOSITORY:-}" = "$RUNNER_REPOSITORY" ] || deny "repository ${GITHUB_REPOSITORY:-unknown}"
[ "${GITHUB_REF:-}" = refs/heads/main ] || deny "ref ${GITHUB_REF:-unknown} is not main"
case "${GITHUB_EVENT_NAME:-}" in
  push|workflow_dispatch|schedule) ;;
  *) deny "event ${GITHUB_EVENT_NAME:-unknown} (pull requests and their follow-ups carry untrusted code)" ;;
esac
