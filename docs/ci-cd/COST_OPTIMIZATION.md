# Cost and runner usage

## What is billed

The repository is public. Standard GitHub-hosted runners (`ubuntu-latest`, `macos-26`, the only labels used)
are free for public repositories; a sampled iOS run reports 0 billable milliseconds on the timing API
(checked 2026-12-29). The account's billing page was not accessible, so larger runners, storage overages or
other charges are not verified here. No paid resource is added by these workflows. If the repository becomes
private, minutes become billable (macOS at a higher multiplier); take the rates from GitHub's current price
list, they are not repeated here.

So the real cost today is waiting time and the concurrency limit, especially for macOS.

## Where minutes went (estimate, 3 weeks, method in RELIABILITY_BASELINE.md)

- About 65 600 first-attempt job minutes: successful 56 700, failed 4 500, cancelled 4 300.
- The four app workflows and the Architecture Gate are over 70% of Linux minutes.
- The Architecture Gate's time was largely the gate job waiting for other workflows (replaced by CI Gate V2).
- Artifacts: 9001 existed; the newest 100 total 1.4 GB. Cache usage could not be read from this environment.

## Levers, in order

1. Do not spend runners waiting (CI Gate V2; ci-recovery does not wait for the re-run it starts).
2. Fewer 429 failures through dependency caching or mirroring (about 154 jobs).
3. Fix the Control emulator disconnect instead of re-running it (77 jobs).
4. Fewer macOS jobs per change (affected apps, two apps per runner).
5. Keep artifact retention short; 30 upload steps exist with 3 to 90 days.

## Cost of this tooling

`ci-recovery`: one short Linux job per failed validation run (none for green runs). `ci-metrics`: one job a
week, 30 min limit.
