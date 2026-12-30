# PR and main recovery (2026-12-29 and 30)

| Problem | Cause | Fix |
|---|---|---|
| Control emulator smoke disconnects | emulator process dies while the Flutter app renders with Impeller (measured, root cause inside the emulator not found) | smoke launches a build with Impeller off; measurements in ANDROID_RELIABILITY |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` after that | the two APKs of one job were signed with different debug certificates (cause not investigated) | uninstall before the smoke install |
| iOS "job was not acquired" | GitHub hosted macOS capacity | two apps per runner, runner-only re-run |
| Architecture Gate red or slow while waiting | a job polled other workflows | event-driven Gate V2 |
| Beauty Deploy smoke 403 | Feature Flags cold start | smoke waits for it |
| `main` would have gone red on merge | #1035 added a security test and workflow rules the CI branch did not meet | fixed on the branch before merging |

Merged as #1039 with the owner's approval, before the iOS jobs of its head had finished.
Other workstreams were told to merge `main`; #1033 and #1037 reported doing so.
