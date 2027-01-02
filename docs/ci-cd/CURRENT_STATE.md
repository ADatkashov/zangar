# Current state (2026-12-30, about 05:10 UTC)

- `main` = `acf22087` (#1039). `main-gate`: `error`, waiting for one iOS job that was not assigned a macOS runner and
  was re-run by the recovery workflow. Other push workflows showed no failure when checked at 04:23 UTC.
- Beauty DEV: migration `V23` applied and the image from `acf22087` deployed, post-deploy smoke passed
  (runs 52677149121, 52677327464).
- Open pull requests of active workstreams: #1033, #1036, #1037, #1050, #1054. All wait on iOS only, by their
  `ci-gate` status; #1036 has an unfinished iOS run. #1038 is the superseded CI draft. Dependabot PRs are open too.
- The bottleneck is macOS runner assignment: every change that starts `iOS build` waits for it.
- Status of each part of the platform: [IMPLEMENTATION_STATUS](IMPLEMENTATION_STATUS.md).
