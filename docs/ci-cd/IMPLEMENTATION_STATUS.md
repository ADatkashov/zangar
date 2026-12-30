# Implementation status (2026-12-30; platform merged as #1039, #1055, #1071)

"Verified" means seen working on GitHub, not only unit tests.

| Area | State | Evidence or gap |
|---|---|---|
| Gate V2 | verified | `main-gate` and `ci-gate` published; on `acf22087` `error` turned `success` after the iOS re-run |
| Android smoke (light, dark, live theme switch) | verified for Control on an Impeller-off build | CI no longer launches the distributed Control APK; the emulator crash with Impeller is worked around, not fixed |
| iOS two apps per runner | verified | on `acf22087` "pro control" took 39 min, "client business" 35 min after a re-run |
| iOS runner recovery | verified | re-ran exactly the unassigned job, which then passed |
| Failure classification and auto-recovery | runs | 2 runs completed successfully; their decisions not reviewed; tests only otherwise |
| Flyway coordination | runs | `Migrations` passed 9 times, 4 cancelled; static checks have unit tests, `validate` is exercised only in CI |
| Secret scan, workflow policy | verified on PRs | 3 known policy findings remain listed in `workflow_policy.py` |
| Smart CI graph and path filters | tests | `tests/test_ci_graph.py` |
| Metrics and flaky report | not run | `ci-metrics.yml` has no run yet; only the baseline exists, so there is no "after" comparison |
| Release manifest | not wired | no workflow calls `artifacts.py` |
| PR report | tool only | run by hand |
| Branch protection | not active | owner imports the ruleset |
| Ephemeral runners, GitLab | documents and code only | nothing provisioned |

## Next

1. Fold `scripts/quality/flaky.py` (merged with #1037) and `scripts/ci/flaky.py` into one.
2. Wire the release manifest into the app workflows.
3. First `ci-metrics` run a week after the merge; compare with the baseline.
4. Find why the Control emulator dies with Impeller and restore launching the distributed APK.
