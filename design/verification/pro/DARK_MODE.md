# Pro dark-mode audit

Scope: every Pro screen in `apps/zangar_pro`, dark theme (`proDarkTheme`), 512x768 dp canvas at 2x
(headless harness). Method: (1) grep of `lib/` for `Color(0x...)` / `Colors.*`; (2) every capture in
`test/support/*_captures.dart` re-rendered in dark; (3) all 132 distinct dark images reviewed on contact
sheets; (4) automated golden-free scan in `test/layout_sweep_test.dart`.

## How to re-capture
`ZANGAR_DARK=1 ZANGAR_SHOTS=<dir> ZANGAR_FONTS=<flutter material_fonts> ZANGAR_DESIGN_FONTS=packages/zangar_design/fonts flutter test test/design_shots_test.dart`
(`test/support/shot.dart` forces `ThemeMode.dark` and appends `_dark` to each file name).

## Hardcoded-colour grep result
~460 literal colours remain in `lib/`; all reviewed. They fall in four groups, none of which is a
light surface on dark: (a) brand greens / white-on-green text (CTA fills, dashboard gradient, profile
header) that are intended to stay fixed; (b) `dark ? darkValue : lightValue` pairs (status pills, schedule
tiles, notices, banners); (c) illustration canvases that take a `dark` flag (`pro_illustrations.dart`,
`state_illustrations.dart`, `pro_state_art.dart`); (d) shadows / scrims (`Colors.black.withValues`).

## Defects found and fixed
| # | Screen | Defect | Fix |
|---|---|---|---|
| 1 | Profile header (60-66, 80) | avatar disc background fixed light mint `0xFFE3F6EB` regardless of theme (found by the new scan, 88x88 light surface in dark) | dark -> `ProPalette.tileDark` in `lib/shell/profile_header.dart` |
| 2 | Map screens 26/27 and job-map sweep screen | stand-in map was always light (`0xFFF1EFE8`); the real map receives `dark` and picks a dark style, so this was a harness defect only | test stand-ins (`shell_captures.dart`, `layout_sweep_test.dart`) now honour `dark` |

## Screens checked (evidence: contact sheets, 6 screens each, labelled with file name)
`design/verification/pro/dark/s00.jpg` ... `s21.jpg`
- s00-s01: splash 01, sign-in 02, OTP 03, waiting 05, linked 06, restricted 08, deactivated 09
- s02-s03: dashboard 10/12 (available, unavailable, new-order notice), availability 14
- s04-s05: orders 15-19 (all/new/active/history), filter 20, new-order detail 21-23
- s06-s08: job detail 24/25 (accepted/cancelled), map 26/27, confirm trip 28, en-route 29/30, arrival 31, on-site 32-33, start work 34, in-progress 35-36, customer 36, problem 37, reschedule 38
- s09-s11: support thread 37, estimate editor/line/preview 38-41, estimate detail 43-45, photos 46-52
- s12-s13: completion report 53-55, success 56
- s14-s15: schedule month/day/week 57-60, availability 60-61, reviews 62-65
- s15-s17: disputes 64-65, profile 66, data/company/specialisation 67-69, app settings/language/theme 70-72, security/passkey/devices 73-75, help 76
- s18-s19: support new/list/thread 77-79, sign-out sheet 80
- s20-s21: empty/error/offline/skeleton states 81-88

Visual verdict: text on every dark surface is legible, card borders are visible against the page
background, status pills (assigned/in-route/on-site/in-progress/completed/cancelled/pending) keep contrast,
and illustrations (state art, silhouette, calendar, server rack) use dark palettes. No unreadable text found.

## Remaining / notes (not fixed, not regressions)
- Server-error illustration (87): rack body `0xFFA3ADBD` is the lightest element in dark; legible and
  intentional, left as is.
- Photo preview 49 shows an empty dark canvas because the harness has no image bytes; not an app defect.
- Photo upload overlay 50/51: the screen behind the dialog is intentionally scrimmed.
- `ProPalette` has no named tokens for the fixed schedule/notice tints (`0xFF173325`, `0xFF3A1D1D`, ...);
  they are inline dark/light pairs. Tokenising them is a follow-up (touches files other agents own).
- Package-token findings: none (no `zangar_design` colour was wrong in dark).

## Automated guard
`test/support/dark_surface_scan.dart` `scanLightSurfaces` walks the rendered element tree and fails on any
opaque near-white (luminance > 0.8) `DecoratedBox` / `ColoredBox` / `Material` at least 24x24 dp. It runs
for every screen of `test/layout_sweep_test.dart` in the dark 450 dp x1 variant (alongside the existing
overflow check in all dark variants). `darkSurfaceAllowList` is empty.
