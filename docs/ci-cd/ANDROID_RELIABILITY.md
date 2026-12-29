# Android emulator smoke

State on 2026-12-29. The root cause is **not proven**.

## Observed
- Control app, API 34, emulator 37.3.10.0: the app starts, night mode is switched on, and within a second the emulator
  process is gone (`error: closed`, then `device 'emulator-5554' not found`, exit 255). Jobs 162711860286 and 162713199087.
- It happens with `-gpu swiftshader` both with Vulkan and with `-feature -Vulkan`.
- The app renders with Impeller on OpenGLES and frames take up to 15 s on the software renderer.

- `-gpu swangle_indirect` did not help: the process died right after the first launch, before the first screenshot
  (job 162771818376; host memory was free, no crash dump was left).
- The failure is intermittent: the same settings on main also pass.

- Emulator 36.2.12 (`emulator-build: 14214601`) died too, at the fourth step (job 162785474882), so neither the
  emulator release nor the graphics options tried so far fix it. Both changes were reverted.

## Open hypothesis
In the two runs with evidence a `screencap` was in flight when the process died (its file is empty). A temporary
workflow compares guest `screencap`, the emulator console screenshot and guest-side GL.

## What the smoke checks
Light start, dark start of a stopped app, then a switch to light and back to dark under the running app. A failure writes
`emulator-diagnostics.txt` (emulator process alive or not, devices, memory, kernel messages, crash data) to the artifact.

## If it fails again
1. Read `emulator-diagnostics.txt`: "none: the emulator process is gone" means the host process died, not the app.
2. Compare variants with repeats before changing the smoke; one green run proves nothing here.
3. Do not remove the theme switch check to get a green run.
