# Android emulator smoke

State on 2026-12-29. The root cause is **not proven**.

## Observed
- Control app, API 34, emulator 37.3.10.0: the app starts, night mode is switched on, and within a second the emulator
  process is gone (`error: closed`, then `device 'emulator-5554' not found`, exit 255). Jobs 162711860286 and 162713199087.
- It happens with `-gpu swiftshader` both with Vulkan and with `-feature -Vulkan`.
- The app renders with Impeller on OpenGLES and frames take up to 15 s on the software renderer.

## Current measure (hypothesis)
`control-app.yml` runs the emulator with `-gpu swangle_indirect` (ANGLE over SwiftShader), a different host GL path.
One green run does not prove it; watch the `emulator_disconnected` signature in the CI metrics report.

## What the smoke checks
Light start, dark start of a stopped app, then a switch to light and back to dark under the running app. A failure writes
`emulator-diagnostics.txt` (emulator process alive or not, devices, memory, kernel messages, crash data) to the artifact.

## If it fails again
1. Read `emulator-diagnostics.txt`: "none: the emulator process is gone" means the host process died, not the app.
2. Next experiment: pin an older emulator build with the action's `emulator-build` input.
3. Do not remove the theme switch check to get a green run.
