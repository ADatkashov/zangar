# Pro layout and accessibility sweep

Test: `apps/zangar_pro/test/layout_sweep_test.dart` (about 30 s). Real Inter/Manrope fonts are loaded from `packages/zangar_design/fonts` (not Ahem), screens are built with the fake APIs from `test/support/capture_fixtures.dart`.

## Variants per screen (18)

Width 320/369/450 dp x text scale 1.0/2.0 x light/dark (12 combinations, locale rotates RU/KK/EN so every locale meets every width/scale/theme), plus RU, KK and EN at 320 dp x2.0 in light and dark. Assertions: no layout exception (`takeException`) in any variant; on the primary variants (first, and 450 dp / x1.0 / light) every `IconButton` has a tooltip and every on-screen `ButtonStyleButton` is at least 48x48 dp.

## Matrix

| Screen | Overflow (18 variants) | Tap target >= 48 | IconButton tooltip | Notes |
|---|---|---|---|---|
| splash | pass | pass | pass | |
| sign-in | pass | pass | pass | |
| home (dashboard) | pass | fixed | pass | `next-job-open`, `assigned-details` were 46 dp high, now 48 |
| orders | pass | pass | pass | |
| schedule | pass | pass | pass | owned by another workstream, no failure found |
| profile | pass | pass | pass | |
| account waiting / restricted | pass | pass | pass | |
| job (assigned / in progress / cancelled) | pass | pass | pass | |
| reviews | pass | pass | pass | |
| disputes | FAIL (recorded) | pass | pass | see below |
| support | pass | pass | FAIL (recorded) | see below |
| availability | pass | pass | pass | |
| notifications | pass | pass | pass | |

## Fixed

- `lib/ui/dashboard_cards.dart`: the two primary buttons `next-job-open` (in-progress card, assigned card) and `assigned-details` were `SizedBox(height: 46)`, below the 48 dp minimum. Now 48.

## Recorded, not fixed (files owned by other workstreams)

- Disputes list (`lib/ui/disputes_screen.dart`): `RenderFlex overflowed by 31 px` (RU) / `11 px` (KK) on the right at 320 dp, text scale 2.0, light and dark. Most likely the status badge (`ZStatusBadge`, `packages/zangar_design`) next to the order title or the date row; the title is `Expanded` already, so the badge itself is wider than the row. Fix needs a wrapping or ellipsised badge label.
- Support list (`lib/ui/support_screen.dart`, key `support-search-toggle`): the search `IconButton` in the app bar has no `tooltip`; add `tooltip: s['...']` (a localised search label).

Both are listed in `_recorded` in the test, which filters only those messages for those screens. Remove the entry when the owner fixes it so the sweep guards the screen again.

## What remains

- Screens not covered because they need richer fixtures or native views: job map (native map), estimate editor/lines/preview, photo flow (`photos_section`, owned elsewhere), job completion/final report, decline/reschedule/problem screens, dispute/support thread details, profile sub-screens, OTP entry. Extend `_screens` in the test with builders from the `*_captures.dart` files.
- Tap-target check covers `ButtonStyleButton` and `IconButton`; tappable rows (`InkWell`/`ListTile`/custom taps) are not enumerated.
- Screen-reader semantics beyond IconButton tooltips (focus order, headings) are not checked.
- Landscape and large-tablet widths are not part of the sweep.
