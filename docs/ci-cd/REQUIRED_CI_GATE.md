# Required CI Gate V2

Code: `scripts/required_ci_workflows.py`, `.github/workflows/ci-gate.yml`, tests `tests/test_required_ci_*`.

It publishes one commit status: `ci-gate` on a pull request head, `main-gate` on a push to `main`. It reads results
once and never waits. It runs on every workflow completion (`workflow_run`), every 15 minutes (sweep) and by hand.

## What is required

The workflows whose own `paths` / `paths-ignore` filters match the changed files. For a pull request the filters of
`main` and of the change are united, so a change cannot drop a check; a workflow the change deletes is not required.
Over 3000 changed files every workflow of the event is required. On `main`, every push workflow GitHub started for
the commit must pass as well.

## Status

| Workflow result | Status | Meaning |
|---|---|---|
| failed, or skipped as a whole | `failure` | code or configuration has to change |
| no failed job ran a single step, cancelled, timed out | `error` | infrastructure or cancel; not green |
| queued, running, not started yet | `pending` | wait |
| all succeeded | `success` | may merge |

`failure` outranks `error`, which outranks `pending`. An unreadable API leaves the previous status in place.
A new workflow with a `pull_request` trigger must be added to the `workflow_run` list in `ci-gate.yml`
(a test enforces it). `pull_request_target` is not used: `tests/test_workflow_security.py` forbids it, so a pull
request has no `ci-gate` until its first workflow completes, which also blocks a merge.

## Observed after the merge (2026-12-30)

- `main-gate` was published on `acf22087` and narrowed from 12 waiting workflows to 1. When GitHub never assigned a
  macOS runner to one iOS job it turned `error`, not `failure`.
- `ci-gate` was published on open pull requests (#1033, #1036, #1037, #1050, #1054).
- The same status turned `success` on its own after the recovery re-run passed.

## Owner step still open

`main` has no active protection, so no status blocks a merge. Import `.github/rulesets/main.json`
(Settings, Rules, Rulesets, New ruleset, Import a ruleset). It requires `foundation-gate`, `registry`, `impact`,
`gitleaks` and `ci-gate`, requires branches to be up to date, and ends direct pushes to `main`, which `AGENTS.md`
currently authorizes. With the macOS queue as it is, `ci-gate` can stay `pending` for a long time.
