# Pro app accessibility audit

Scope: `apps/zangar_pro` only. Automated evidence: `apps/zangar_pro/test/accessibility_test.dart`
(contrast helper: `test/support/contrast.dart`, WCAG 2.x relative luminance, real `zangar_design` /
Pro theme colours). Tap targets (48 dp) and unlabelled `IconButton`s are already swept by
`test/layout_sweep_test.dart` (see LAYOUT_SWEEP.md); not duplicated.

## Checked

| Area | Method | Result |
| --- | --- | --- |
| Muted/ink/primary/danger text on background, card, primaryContainer (light + dark) | contrast ratio, 4.5:1 | pass, except the package findings below |
| On-colour pairs (onPrimary, onDanger, onPrimaryContainer), 4 status colour pairs (light + dark) | contrast | pass |
| Job status pills, all 7 statuses, light + dark | contrast of rendered text/background | 1 failure fixed (in-progress, light) |
| Availability card (white text on emerald / slate gradient) | contrast of rendered gradient stops and subtitle | failures fixed (emerald stops, subtitle alpha) |
| Bottom navigation | semantics: label, button, selected state | pass (already correct) |
| Job progress stepper | semantics: label per step, selected on current | pass (already correct) |
| Status pill | one labelled node, no duplicate child nodes | pass (already correct) |
| Pushed-screen back button | labelled button | pass |
| Headings | `isHeader` on screen titles | gaps fixed, see below |

## Fixed (app code)

- Availability switch announced no name: now labelled with the card title (`availableForOrders`) and
  exposes the toggled state; decorative status dot excluded from semantics.
- Headings: job details title (`job_screen.dart`), `ProPushHeader` title (all pushed screens built on
  it), dashboard "My jobs today", profile band title are now `header: true`.
- Contrast: white text on the "available" gradient was 4.37:1 (subtitle at 85% alpha 3.60:1); stops
  darkened `#0A8A5C/#0C8B5E` to `#08805A/#0A8160`, subtitle alpha 0.85 to 0.95. Small colour shift from
  the reference (record in the matrix deviation list if the owner objects).
  In-progress pill text `#2F7D1E` on `#E2F3CF` was 4.41:1; now `#2A7019`.

## Findings in read-only packages (not fixed)

Token pairs below 4.5:1 for body text in `packages/zangar_design/lib/src/tokens.dart`
(asserted as "still failing" in the test so a package fix is noticed):

- light `muted` `#6B7280` on `primaryContainer` `#EEF0FF`: 4.26
- dark `muted` `#A8AABC` on `primaryContainer` `#334282`: 4.23
- dark `danger` `#EC7C8A` on `primaryContainer` `#334282`: 3.62

Pro overrides `primaryContainer` (`#D1FAE5` light, `#064E3B` dark) so these pairs are not hit by Pro
screens that use the Pro theme; recorded for the package owner. Light `muted` on the Pro background
is 4.52:1 (passes with 0.02 margin; any change of background must be re-checked).

## Remaining / not covered

- Reading order and heading structure were verified on dashboard, job details, support only; schedule,
  profile sub-screens, reviews not individually asserted (profile band and pushed headers covered
  through shared widgets).
- Photos (`Image.network` in job photo row, report photos, photo grid) have no semantic label; they
  are evidence thumbnails without alt text from the API. Needs a product decision (e.g. "Before photo 1").
- Rating stars (`starsRow`) are silent icons; the numeric rating text beside them is announced.
- CustomPaint illustrations / brand mark: brand mark is labelled `ZANGAR`; state illustrations rely
  on adjacent title text (decorative); not individually asserted.
- Contrast of gradient overlays on the profile band and text over photos not computed.
- Device-only: TalkBack and VoiceOver focus order, swipe navigation, live-region behaviour of
  snackbars/errors, switch/button announcements per platform, Switch Access, font-scale 200% on a
  real device, Reduce Motion.
