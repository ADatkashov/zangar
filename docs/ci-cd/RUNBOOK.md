# CI/CD runbook

General rule: find the first failing step and read its log. Never skip, delete or weaken a required check, never
add `continue-on-error` to get green, never cancel another workstream's runs without agreement.

## Rerun rules

| Cause | Action |
|---|---|
| Runner lost, "not acquired", registry or download 429/5xx, DNS or TLS reset | Re-run failed jobs, at most twice |
| Compilation, test, lint, gate or scan finding | Do not re-run. Fix, push |
| Same infrastructure error a third time | Stop; record the evidence; treat as an outage or a defect in the step |
| Test that passed on re-run | It is flaky: record it and fix it; the green re-run does not close it |

Commands wrapped in `scripts/ci/retry_infra.py` already retry infrastructure errors and fail at once on
functional ones. Re-run: `gh run rerun RUN_ID --failed`. A re-run uses the same commit and workflow file, so a
fix needs a new commit.

## Stuck or red `ci-gate`

With `ci-gate.yml` (PR #1038; a commit status, judged by code from the default branch):

1. Open the status link and read which workflows are failing or missing.
2. `failure` is a code result: fix it. `error` is infrastructure, cancellation or timeout: re-run that workflow;
   the gate re-judges by itself on completion, and a 15 minute sweep covers a lost event.
3. A workflow stays missing: check that its file parses and the PR has no merge conflict (GitHub starts no
   `pull_request` runs for a conflicted PR), then push a commit.

On commits made before that change, `ci-gate` is a job in `architecture.yml` that polls once for 40 minutes: after
re-running the failed workflow, wait for success and then re-run the `ci-gate` job.

## Red main

1. Freeze merges. Identify the first red commit and workflow.
2. Infrastructure cause: re-run failed jobs (rules above).
3. Otherwise revert that commit through a PR (`git revert`, never a force push), or push a small forward fix if it
   is obvious and faster. The author of the change owns the follow-up.
4. Nothing is released while `pr_status.py --require-release-ready` fails.

## Hosted runner not acquired

The job ends with no steps and the annotation "was not acquired by Runner of type hosted". For `ios.yml` on main,
`ios-runner-recovery.yml` re-runs it automatically (at most 3 attempts) and then re-opens the TestFlight DEV gate.
Elsewhere re-run failed jobs by hand. This is GitHub capacity: check githubstatus.com; do not move jobs to
self-hosted runners because of it (RUNNER_ARCHITECTURE.md).

## Secret finding

1. Treat the value as compromised the moment it was pushed to this public repository, even on a branch.
2. Rotate or revoke it at the issuer first. Ask the owner when the secret is theirs (signing keys, provider keys).
3. Remove it from the tree. History rewriting needs the owner's decision and does not replace rotation.
4. Read redacted output only; never paste the value into logs, issues or chat.
5. A real false positive: a narrow entry in `.gitleaks.toml` with the reason. No path-wide or rule-wide ignores.

## Migration version collision

Two branches add the same Flyway version: `scripts/architecture_quality.py` fails with "Duplicate Flyway version"
once both are in one tree, which can be only after the first one merges.

1. The migration already on main keeps its number. Never edit or renumber an applied migration.
2. The later PR renumbers its own, unapplied file to the next free version after updating from main.
3. If the later file was already applied to DEV from a branch, do not repair history by hand: involve the
   database workstream.

## Self-hosted runner problems

No workflow targets self-hosted runners today. If one is registered later: a job refused with "this runner
refuses the job" is the hook working (RUNNER_ARCHITECTURE.md). Unhealthy or suspicious container: stop it, remove
it with its volume, remove the runner in repository settings, rotate anything it could read.
