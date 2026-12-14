# Visual conformance matrix (pixel-perfect audit)

Owner requirement (2026-12-14): every unique reference JPEG must be compared with the real Flutter screen.
Functional statuses (IMPLEMENTED / BACKEND_INTEGRATED / DEV_VERIFIED) live in the per-app matrices and **do not imply visual conformance**.

Visual statuses: `UI_IMPLEMENTED` → `DESIGN_IN_PROGRESS` (known diffs) → `DESIGN_LOCAL_VERIFIED` (headless capture compared to the reference) → `DESIGN_VERIFIED` (device / DEV emulator screenshot compared). `BLOCKED` needs a named blocker.

## How to capture locally (no emulator, no CI needed)

1. Flutter 3.50.1 (CI version): `flutter` from `https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.1-stable.tar.xz`.
2. Pro helper `apps/zangar_pro/test/support/shot.dart` (`captureScreen`) renders a screen at **512×768 dp @2x = 1024×1536 px** (the reference size; at this canvas standard Material sizes match the mocks) with the real Inter/Manrope fonts, any theme/locale/text scale. Run with
   `ZANGAR_SHOTS=<dir> ZANGAR_FONTS=<flutter>/bin/cache/artifacts/material_fonts ZANGAR_DESIGN_FONTS=packages/zangar_design/fonts flutter test test/design_shots_test.dart`.
3. `python3 scripts/design_compare.py <reference.jpeg> <capture.png> <out.png>` → `[reference | capture | 50% overlay]`.
4. Native MapLibre cannot render headless: tests inject a neutral map stand-in (`mapBuilder`); the real map is verified only on a device/emulator (DESIGN_VERIFIED).

## Matrix

| App | Ref # | Reference file | Screen | Flutter | Visual status | Functional | Remaining diffs / accepted deviations | Evidence | SHA |
|---|---|---|---|---|---|---|---|---|---|
| Pro | 27 | `WhatsApp Image 2026-12-12 at 22.22.32 (3).jpeg` | Маршрут до клиента | `apps/zangar_pro/lib/ui/job_map_screen.dart` | DESIGN_LOCAL_VERIFIED | BACKEND_INTEGRATED (job data) + SDK routing | Map layers button omitted (no layers in SDK, would be a dead control); destination is an SDK circle marker, not the house pin; ZANGAR PRO brand row above the title is app chrome shared by all refs and not added per screen; real map tiles unverified headless | `design/verification/pro/ref27-route.jpg` | see PR |
