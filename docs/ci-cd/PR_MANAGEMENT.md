# Pull request management and release readiness

## Report

```
python3 scripts/ci/pr_status.py --repo ADatkashov/zangar            # markdown
python3 scripts/ci/pr_status.py --repo ADatkashov/zangar --json
python3 scripts/ci/pr_status.py --repo ADatkashov/zangar --require-release-ready   # exit 1 = do not release
```

It only reads (GitHub GET requests; local `git fetch` of PR heads and unreferenced simulation commits). It never
merges, pushes or comments. It reports, per open PR: commits behind main, conflicts with main, checks that are
failing, pending, missing on the current head or belonging to another SHA, unresolved review threads, draft and
fork state; and across PRs: shared files, textual conflicts after a simulated squash of one into main, stacked
dependencies and a suggested merge order. Data it cannot read (for example the review-thread endpoint, which exists
only in Claude Code sessions) makes the PR "not ready", never "ready".

Limits: conflicts are textual. Semantic collisions (two Flyway migrations with one version, two changes to one
contract) show only as shared files, or in CI after the branch is updated. The order is a suggestion.

## Merge queue

Not available here. GitHub offers merge queues to organization-owned repositories (public ones, or private ones on
Enterprise Cloud); this repository is public but owned by a user account. The script reads the owner type on every
run, so the answer changes if the repository moves to an organization. Before enabling a queue then, the required
workflows must also handle the `merge_group` event (today `ci-gate` runs on `pull_request` only).

## Serialized merging (the alternative)

One merger at a time, one PR at a time:

1. Run the report. Take the first PR of the suggested order that is not a draft.
2. If it is behind main, its owner merges main into the branch (no force push, no rewrite) and resolves conflicts.
3. Wait for every required check on the new head. Green on an older head does not count.
4. Require zero unresolved review threads.
5. Squash-merge pinned to the judged head, so a late push cannot slip in:
   `gh api -X PUT repos/ADatkashov/zangar/pulls/N/merge -f merge_method=squash -f sha=HEAD_SHA`
6. Wait until main's workflows for the merge commit are green. If red, follow "Red main" in RUNBOOK.md; merge
   nothing else first.
7. Run the report again: the order changes after every merge.

`NEXT_TASK.md` is appended to by every workstream and causes most conflicts. Keep the handoff edit small and add
it last, just before the final CI run.

## Enforcement gap (found 2026-12-29)

`.github/rulesets/main.json` declares the required checks, but the GitHub API reports no active ruleset or branch
protection on `main`. Until the owner imports it (Settings, Rules, Rulesets, New ruleset, Import), nothing but the
procedure above stops a red merge or a direct push. Note that the ruleset requires pull requests, which also ends
the direct-push authorization of AGENTS.md; that is an owner decision.

## Release readiness (APK rule)

APKs are handed out only when all of these hold for one exact main commit:

1. No open pull requests (drafts included).
2. Every push workflow of that commit succeeded (`architecture` and `secret-scan` must have run; path-filtered
   ones must be green if they ran). The judgement is `scripts/ios/green_main.py`, evaluated without waiting.
3. All four DEV APKs come from a successful run of their app workflow at that commit, artifact not expired. App
   workflows are path-filtered, so dispatch the missing ones on main (`workflow_dispatch`); an APK from an older
   commit does not count.

This is for DEV APKs. Store bundles remain the manual `android-release.yml`, which has its own gate.
