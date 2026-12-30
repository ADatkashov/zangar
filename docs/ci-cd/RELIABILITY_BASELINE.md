# Reliability baseline (before the CI/CD platform changes)

## Method

- Source: GitHub REST API, collected 2026-12-29 (about 18:45 UTC). Window 2026-12-08 to 2026-12-29.
- All 10876 runs (complete; listed per day, no day exceeded the API's 1000-result cap).
- Job details for 2703 runs: every failed and re-run run, half of the cancelled ones, the 40 newest successful
  first attempts of each workflow. Job totals are weighted per workflow and outcome (mean of the sample times
  the number of runs); 25 runs are in groups with no sample. This is an estimate, not a meter.
- Jobs repeated by a partial re-run are counted once.
- Failure classes: up to 24 logs per workflow, job and failed step, plus annotations of jobs that never started.
- Recompute: `python3 -m scripts.ci.metrics --repo OWNER/REPO --days N --out ci-metrics`.

## Headline

| Metric | Value |
|---|---|
| Runs / per day | 10876 / 513 |
| Success / failure (of success + failure) | 92.55% / 7.45% |
| Cancelled runs | 844 (7.8%) |
| Successful run duration avg / P50 / P95 | 336 s / 152 s / 999 s |
| Re-run runs | 306 (2.8%) |
| Infrastructure share of real job failures | 27.7% |
| MTTR on main, P50 / avg / P95 | 0.6 h / 2.8 h / 9.8 h (87 recoveries) |
| PR open to merge, P50 / P95 | 0.2 h / 7.4 h (867 merged) |
| Deployments (deploy, apply, realm, TestFlight publish) | 98, 4.6 per day |
| Change failure rate (failed / all deploy-type runs, gate refusals included) | 22.9% |
| Queue time Linux P50 / P95 | 7 s / 323 s |
| Queue time macOS P50 / P95 | 335 s / 2621 s |
| Estimated runner minutes | Linux 67 800, macOS 5 000 |
| Cache restore hit rate (1011 sampled logs, mostly failed jobs) | 98.8% |

## Per workflow (largest by runner minutes)

| Workflow | Runs | Failure rate | Re-run attempts | P50 / P95 s | Est. minutes |
|---|---|---|---|---|---|
| architecture | 2236 | 6.2% | 69 | 54 / 1089 (includes the waiting gate) | 12 600 |
| control-app | 776 | 8.1% | 60 | 667 / 1420 | 11 500 |
| client-app | 773 | 6.6% | 21 | 751 / 1384 | 9 700 |
| business-app | 804 | 4.1% | 27 | 656 / 1196 | 8 700 |
| pro-app | 792 | 2.4% | 13 | 662 / 1292 | 8 600 |
| ios | 140 | 29.2% | 67 | 1804 / 5108 | 5 000 (macOS) |
| home-services | 654 | 15.0% | 16 | 327 / 548 | 4 800 |
| dev-app-login-capture | 321 | 64.1% | 6 | 310 / 861 | 1 700 |
| ios-testflight-dev | 131 | 39.6% | 33 | 358 / 1447 | 1 300 |

## Main causes

1. Download rate limits (429) in Android, Gradle and Docker builds: about 154 jobs.
2. macOS runner never acquired: 156 jobs.
3. Control app emulator disconnects right after install and launch: 77 jobs (1 to 2 in other apps). Recurrent
   enough that a retry is not a fix.
4. Test failures: about 132 jobs. Tests that failed and passed on the same commit:
   `SpecialistInviteApiTest.inviteAcceptAutoLinksByVerifiedPhoneAndIsIdempotent` (2 times) and
   `RealtimeApiTest.aNewOrderReachesExactlyItsParties` (once), both Home Services. Of 155 jobs that later passed
   on the same commit, 152 name no failed test.

## JSON contract (for ZANGAR Control; the UI is owned elsewhere)

`ci-metrics.yml` uploads `metrics.json`, `flaky-tests.json` and `report.md`. Additive changes keep
`schema_version`; a removed or renamed field raises it. Unknown values are `null`, never 0. Rates are 0 to 1.

`metrics.json`: `schema_version` (1), `generated_at` (UTC), `window {first_day,last_day,days}`,
`sampling {runs,runs_with_job_details,runs_in_strata_without_job_details,days_truncated_by_api}`,
`totals {runs, conclusions, events, success_rate, failure_rate, rerun_runs, retry_rate, runs_per_day,
successful_run_duration_seconds, queue_seconds{linux|macos}, runner_minutes{os}, billing, mttr_hours_main,
main_workflows_still_red, pr_merge_hours, deployments, deployments_per_day, change_failure_rate}`
(every distribution is `{count,avg,p50,p95}`), `failures {failed_jobs, judged, by_class, by_signature[{class,
signature,jobs}], infrastructure_share, transient_dependency_jobs}`, `cache {restores,misses,hit_rate,logs_read}`,
`workflows[{workflow,runs,failures,cancelled,failure_rate,reruns,duration_seconds,runner_minutes}]`,
`noisiest_workflows[]`, `slowest_jobs[{workflow,job,count,avg,p50,p95}]`,
`hung_runs[{workflow,run_id,status,age_minutes}]` (unfinished over 90 min),
`pr_blockers[{pull,draft,failing[]}]`, `release_readiness {main_latest{workflow:{conclusion,sha,run_id}},
red_on_main[]}`.

`flaky-tests.json`: `tests[{test,component,signature,suspected_cause,owner,status(suspected|recurring),
frequency,occurrences[{sha,runner,job_id,at}]}]`, `candidate_jobs`, `logs_read`,
`passed_on_same_commit_without_a_failed_test`. Suspected cause and owner are heuristics. Nothing is disabled.
A pull request run tests a merge commit, so "same commit" can still include a change of the base branch.

The weekly job is limited to about 700 API requests (the workflow token allows 1000 an hour), so its sample is
smaller than this baseline's; compare `sampling` before comparing numbers.

## Comparison
The weekly `CI metrics` report prints these numbers beside the current window (`scripts/ci/metrics_baseline.json`). First-attempt and recovery success were not measured for the baseline and are shown as such.
