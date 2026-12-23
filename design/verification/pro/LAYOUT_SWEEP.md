# Pro layout and accessibility sweep

Test: `apps/zangar_pro/test/layout_sweep_test.dart` (about 70 s, 42 screens). Real Inter/Manrope fonts are loaded from `packages/zangar_design/fonts` (not Ahem), screens are built with the fake APIs from `test/support/capture_fixtures.dart`.

## Variants per screen (18)

Width 320/369/450 dp x text scale 1.0/2.0 x light/dark (12 combinations, locale rotates RU/KK/EN so every locale meets every width/scale/theme), plus RU, KK and EN at 320 dp x2.0 in light and dark. Assertions: no layout exception (`takeException`) in any variant; on the primary variants (first, and 450 dp / x1.0 / light) every `IconButton` has a tooltip and every on-screen `ButtonStyleButton` is at least 48x48 dp.

## Matrix

All screens below pass overflow (18 variants), tap target >= 48 (ButtonStyleButton, IconButton, ListTile rows) and IconButton tooltip, except where noted.

| Screen | Status | Notes |
|---|---|---|
| splash, sign-in, OTP code entry (6 cells) | pass | OTP reached through the phone step with a fake challenge |
| home, orders, schedule, profile, account waiting / restricted | pass | `next-job-open`, `assigned-details` were 46 dp, now 48 |
| job (assigned / in progress / cancelled), job map | pass | map replaced by a flat stand-in widget |
| estimate editor (with lines), line editor (new / edit), estimate preview, estimate detail (proposed / approved / rejected) | fixed | see Fixed |
| photo kind (before / after, with uploaded photos) | pass | opened from the job screen |
| decline, reschedule, problem report | fixed | status pill overflow (decline, reschedule) |
| reviews, availability, notifications | pass | |
| profile sub-screens: data, specialization, security, company, language, theme, help | pass | opened from the profile tab |
| disputes list | pass | fixed on main (wrapping title/badge row) |
| support list | fixed | `support-search-toggle` tooltip added (RU/KK/EN) |
| completion report, final report | FAIL (recorded) | other workstream |
| dispute thread, support thread, support new | FAIL (recorded) | other workstream |

## Fixed

- `lib/ui/dashboard_cards.dart`: `next-job-open`, `assigned-details` 46 -> 48 dp.
- `lib/ui/support_screen.dart` + `localization/support.dart`: tooltip `supportSearchTooltip` on `support-search-toggle`.
- `lib/ui/estimate_editor_screen.dart`: line row total wrapped in `Flexible(FittedBox)` (overflow up to 25 px at 320 dp x2); subtotal label `Expanded` (33 px).
- `lib/ui/estimate_line_screen.dart`: sum in the total bar `Flexible(FittedBox)` (67 px); edit-mode title field 43 -> 51 dp so the clear IconButton is a full 48 dp target inside the 1.2 dp border (kept deviation: field is 8 dp taller than reference 40).
- `lib/ui/job_decline_screen.dart`, `lib/ui/job_reschedule_screen.dart`: the order card status pill was a non-shrinking sibling of the title (30/78/46 px overflow); now `Flexible`, 2 lines.

## Recorded, not fixed (files owned by other workstreams)

Listed in `_recorded` in the test (`RenderFlex overflowed` only, at 320 dp x2); remove the entry when fixed. `SWEEP_DUMP=1 flutter test test/layout_sweep_test.dart --plain-name "sweep: <screen>"` prints the widget location.

- Completion report: `lib/ui/job_final_report_screen.dart:147` Row, 15 px.
- Final report: `lib/ui/job_completion_screen.dart:134` Row, up to 76 px.
- Dispute thread: `lib/ui/disputes_screen.dart:321` Row, 2.9 / 23 px.
- Support thread and support new (request list card): `lib/ui/support_screen.dart:270` Row, 48 px.

## What remains

- Post-confirm completion success state is not swept (the flow leaves async work behind the replaced app and produced "deactivated widget" test noise); covered by capture pro55.
- Tap rows are checked for `ListTile` only; custom `InkWell`/`GestureDetector` rows are not enumerated.
- Screen-reader semantics beyond IconButton tooltips are not checked; landscape and tablet widths are not part of the sweep.
