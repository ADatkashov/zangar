# iOS CI reliability

Scope: `ios.yml`, `ios-runner-recovery.yml`, `ios-testflight-dev.yml`, `.github/actions/ios-flutter-setup`,
`scripts/ios/`. Hosted runners only, no paid resources.

## Evidence (runs from 2026-12-08 to 2026-12-29)

`ios.yml`: 145 runs, 63 success, 51 cancelled, 26 failure, the rest still running.

| Finding | Value |
|---|---|
| Failed runs whose every non-passing job never got a runner | 26 of 26 (17 pull request, 9 main) |
| Failed runs caused by a build error, simulator, CocoaPods or disk | 0 |
| Successful app job duration (407 jobs) | p50 17.3 min, p95 22.3 min, max 26.9 min |
| Step p50: setup / release build / simulator build / launch smoke | 73 s / 311 s / 244 s / 330 s |
| Failed "Green main gate" job records | 76: `ios.yml` failed 68, `ios.yml` still pending after 50 min 7, other 1 |

GitHub's annotation on a lost job: "The job was not acquired by Runner of type hosted even after multiple
attempts", with "Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue
times". GitHub cancels such a job after about 15 minutes. In the sample the share of lost requests did not
rise with the number of this repository's macOS jobs already running, so throttling `max-parallel` would not
fix it; asking for fewer runners does reduce the chance that a run loses one. The sample of job records is
partial, so treat the correlation as indicative.

Cancelled runs with a runner are superseded pull request commits (`cancel-in-progress`), well under the job
timeout.

The TestFlight DEV gate is correct, not faulty: it refuses a commit whose iOS build did not run. The noise
comes from the lost runners behind it.

## Changes

1. **Two apps per runner.** A full run requests 2 macOS runners instead of 4. Each app keeps the same
   checks (`scripts/ios/build_app.sh`): unsigned release device build, bundle id, simulator build, light and
   dark launch with screenshots. A failing app does not stop the other one, and fails the job. The simulator
   boots once per job and `build/` is removed between apps. Job timeout 35 to 65 minutes.
   Trade-off: one lost or failed runner now takes two apps with it, and a two app change runs them in sequence.
2. **Runner recovery covers pull requests** of this repository (not forks). A run is re-run only if the pull
   request is still open at that commit, checked before and after the pause, so a re-run can never cancel
   the run of a newer commit. 6 attempts (was 3, then 4) with pauses of 10, 20, then 30 minutes. Detection is
   unchanged: build errors, timeouts and manual cancels stay red.
3. **Gate diagnostics.** When the gate rejects a commit it says whether `ios.yml` lost its runners or a job
   failed. The verdict is unchanged.
4. **Pinned Xcode** 26.6 (today's image default) in the setup action, used by CI and both TestFlight
   workflows. If the image drops it, the job fails and lists what is installed. Flutter stays 3.50.1; a test
   keeps the three workflows equal.
5. **Bounded simulator boot.** 10 minutes, then erase and one more boot. Install and launch are never
   retried. No boot failure was observed; this bounds a hang that would otherwise burn the job timeout.
6. **Diagnostics.** A failed app leaves `shots/<app>/diagnostics.txt` (Xcode, disk, simulators) next to the
   existing app log and crash reports in the run artifact.
7. **Caching.** One SwiftPM and CocoaPods cache per set of lock files instead of one per app (about 650 MB
   each against a 10 GB repository quota). Only public package downloads are cached. `DerivedData` is not
   cached: large, and stale entries are hard to detect. Changing `runner_recovery.py` no longer builds every
   app.

Tests: `tests/test_ci_ios_shards.py`, `tests/test_ci_ios_reliability.py`, `tests/test_ios_*`.

## Not verified until run on GitHub

- Nothing here has run on a macOS runner. Disk space and duration of a two app job, the Xcode path, and the
  boot watchdog with the real `simctl` need the first runs. The boot test uses a fake `xcrun`.
- Recovery changes take effect only from the default branch. Whether a re-run started with `GITHUB_TOKEN`
  emits `workflow_run` events is not verified; anything event driven (CI Gate) must not rely on it until
  it has been observed.
- Open pull requests pick up the sharded workflow with their next push or branch update. Re-running an old
  run uses the old workflow.

## Limits and follow-ups

- Hosted macOS capacity is outside our control. Recovery and sharding reduce the effect, not the cause.
- The Flutter SDK cache (2 GB) takes most of the setup step; booting the simulator during the build could
  save one to three minutes per job but competes with `xcodebuild` for memory. Measure before doing either.
