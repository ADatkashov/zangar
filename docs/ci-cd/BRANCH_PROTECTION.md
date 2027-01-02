# Protection of `main`

**State on 2027-01-02: applied by the owner** (ruleset `31093027`, created 13:04 UTC, enforcement active, bypass list
empty). Checked the same day with `GET /repos/ADatkashov/zangar/rules/branches/main`: deletion, non-fast-forward, pull
request and the five required checks are in force. A direct or force push was not attempted. Writing a ruleset from an
agent session is refused, so only the owner can change it.

GitHub also reports `require_extra_approval_for_unattributed_changes: true` in the live pull request rule, which the
file does not set; its effect on agent pull requests has not been verified.

## Apply it again (owner, about a minute, free on a public repository)
1. Open <https://github.com/ADatkashov/zangar/settings/rules>.
2. **New ruleset** → **Import a ruleset** → choose [`.github/rulesets/main.json`](../../.github/rulesets/main.json)
   (download it from `main`).
3. Check: enforcement **Active**, target **Default branch**, bypass list **empty**. **Create**.

Rollback: set the ruleset's enforcement to **Disabled** on the same page.

## What it enforces
| Requirement | Rule |
|---|---|
| No direct pushes | pull request required, 0 approvals, so agents can still merge their own green pull requests |
| No merge without green CI | required checks `foundation-gate`, `registry`, `impact`, `gitleaks`, `ci-gate`, each only from GitHub Actions |
| No force push, no deletion | `non_fast_forward`, `deletion` |
| No bypass | `bypass_actors: []` |

`main-gate` is not a required check: it is published on the merge commit, so it cannot exist before the merge.

## Branches need not be up to date
`strict_required_status_checks_policy` is `false` on purpose. With several agents merging, "up to date" would restart
every open pull request's CI on each merge, and with slow builds a pull
request could stay behind for ever. The cost: two changes that are green apart can break together. `main-gate` on every
merge commit is what catches that; a red `main-gate` is fixed or reverted before further merges.

The iOS build of app changes is also checked only there (owner decision 2026-12-31, see `docs/mobile/IOS.md`); it
returns to `ci-gate` before TestFlight is set up.

## Compatibility
- Dependabot: `ci-gate` is published by `workflow_run`, which has the permission to write it for Dependabot heads too.
- Workflows: none pushes to `main` or writes repository contents.
- A pull request over 300 files stays blocked: the gate cannot prove that GitHub ran every workflow. Split it.
- Limit: any workflow of a same-repository branch that asks for `statuses: write` could publish `ci-gate`; review
  workflow changes (`tests/test_workflow_security.py`).
