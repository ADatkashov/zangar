# Retry policy

Code: `scripts/ci/recovery.py`, `.github/workflows/ci-recovery.yml`. Only transient infrastructure causes are
retried ([classification](FAILURE_CLASSIFICATION.md)). `rerun-failed-jobs` only.

## When nothing is re-run

- Any failed job (aggregate gates aside) is not positively transient.
- The run was cancelled, or a newer run of the same workflow and branch exists.
- The event is not `push` or `pull_request` (manual, scheduled and deploy chains are excluded), or the run is from a fork.
- The workflow is not on the allow list. Deploy, apply, database, TestFlight, release and DEV workflows are not on it.
- Image workflows on anything but `pull_request`: a successful re-run of the build would start the publish job.
- A non-PR run has a job named deploy, release, provision or migrate.
- `iOS build`: owned by `ios-runner-recovery.yml` (main and pull requests).

## Limits

| Class | Highest attempt | Backoff (doubles per attempt) |
|---|---|---|
| RUNNER_CAPACITY | 3 | 120 s |
| DEPENDENCY | 3 | 120 s |
| NETWORK | 3 | 30 s |
| INFRASTRUCTURE | 2 | 60 s |

- The attempt limit is GitHub's `run_attempt`, so it also stops loops.
- Retry budget: 30 re-run attempts across the repository in 24 h, manual ones included (about 15 a day were observed).
- Circuit breaker: 3 or more re-run runs of one workflow in 6 h with none green stops further retries of it.
- Dedup and idempotency: one concurrency group per run; the attempt is re-read after the backoff; the re-run
  request is sent once, and if it errors the state is read instead of repeating it.
- GitHub API unavailable: reads are retried (5, 10, 20 s); then the job fails and re-runs nothing.
- The job never waits for the re-run it started. The CI Gate judges the new result by itself.
- Audit: job summary and artifact `ci-recovery-audit-<run>-<attempt>` (30 days): decision, reason, class,
  signature and evidence per job.

Inside a job, `scripts/ci/retry_infra.py` still retries single build commands for download errors (now with
exponential delay). The service image builds use `scripts/ci/gradle_retry.sh`
([dependency cache](DEPENDENCY_CACHE.md)).

## Security

`workflow_run` runs the default branch's workflow and scripts. No pull request code is checked out, no secrets
are used, logs are only pattern matched and sanitized before printing. `actions: write` exists on that one job.

## Replay on history

Applied to first attempts of failed or re-run runs of allow-listed workflows: 211 would be retried, 172 left
red, 77 had no log to judge. Of the 211, 117 had been re-run by hand: 105 went green, 10 failed, 2 were cancelled.

## Not yet verified

It has not run on GitHub: `workflow_run` starts only once the file is on `main`. Whether a re-run requested with
the workflow token raises a new `workflow_run` event is not verified; if it does not, there is one automatic
retry per run instead of up to two. Try by hand without changing anything:
`python3 -m scripts.ci.recovery --repo OWNER/REPO --run-id N --dry-run`.
