# Android emulator smoke

State on 2026-12-29. The trigger is measured; why the emulator process dies is **not known**.

## Observed (Control app)
The emulator process disappears (`error: closed`, `device 'emulator-5554' not found`) at any step: first launch, dark start
or a theme switch. Host memory is free and no crash dump is left.

| Variant | Survived |
| --- | --- |
| Impeller, `-gpu swiftshader -feature -Vulkan`, API 34, emulator 37.3.10, guest screencap | 2 of 4 |
| Impeller, emulator console screenshot | 0 of 4 |
| Impeller, `-gpu guest` (the emulator used swangle) | 0 of 4 |
| Impeller, `-gpu swangle_indirect` / emulator 36.2.12 (one run each) | 0 |
| Impeller, release APK with `--ez enable-impeller false` (ignored in release mode) | 0 of 4 |
| Impeller, API 33 image | 2 of 4 |
| Impeller, API 35 image | 2 of 3 (one attempt cancelled) |
| **Built with Impeller off**, three rounds of theme switching | **6 of 6** |

## Current measure
`control-app.yml` builds a second APK with `EnableImpeller=false` for the emulator smoke. The distributed APK is unchanged and
is only installed there.

Since 2026-12-31 `client-app.yml`, `business-app.yml` and `pro-app.yml` build the same kind of APK on `main`, and
`dev-app-login-capture.yml` uses it for every role: that day Client and Business captures of the distributed APK lost the
emulator three times (`Failed to bind to texture: invalid color buffer`, then `device not found`).

**Lost coverage:** CI no longer launches the distributed Control APK with its real renderer, and DEV capture screenshots of
all apps are drawn without Impeller. A defect that shows only with Impeller would be missed; check on a real phone before a
release. The Client, Business and Pro emulator smoke still runs the distributed APK.

## What the smoke checks
Light start, dark start of a stopped app, then a switch to light and back to dark under the running app. A failure writes
`emulator-diagnostics.txt` (emulator process alive or not, devices, memory, kernel messages, crash data) to the artifact.

## If it fails again
1. Read `emulator-diagnostics.txt`: "none: the emulator process is gone" means the host process died, not the app.
2. Compare variants with repeats before changing the smoke; one green run proves nothing here.
3. Do not remove the theme switch check to get a green run.
4. Retry the distributed APK with Impeller after an emulator or Flutter upgrade and drop the extra build if it survives.

## Pull requests (owner decision 2026-12-31)
The DEV APK and emulator smoke run on a pull request only when it changes Android files, dependencies or the APK
pipeline (`scripts/ci/needs_apk.py`); otherwise only after merge to main and by dispatch. A build or launch break in
plain Dart or asset changes therefore shows up as a red `main-gate`. Analyze and tests run on every pull request.
