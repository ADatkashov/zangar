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

## Fixed (semantics, no visual change)

Screen-reader-only strings are RU/KK/EN in `lib/ui/localization/a11y.dart`. The only user-visible text
difference is the long-press tooltip of the schedule arrows and of the sign-out sheet close button.

- Photos: grid tiles, job photo row, report before/after photos, the full-screen viewer, the
  pre-upload preview and the upload queue are labelled by kind (numbered where the photo exists on the
  server, e.g. "Before: photo 1"). A group without a photo gets no label.
- Rating: stars are one spoken value ("Rating 4 out of 5") and the number beside them is not repeated
  (review card, review details). The average in the reviews summary and profile band says the same.
  Filter chips are spoken in words instead of the star glyph.
- Review criteria chips say yes/no (previously only the check/minus glyph showed it).
- Schedule: title, orders-section title and company-schedule title are headings; week and month days
  speak weekday, date and number of orders once (month column letters excluded); previous/next arrows
  are named (both used to say "Day"/"Week"/"Month"); company schedule rows read as one item.
- Availability screen: title and section titles are headings; back control and switch are named.
- Profile sub-screens: `ProfileGreenScaffold` title and help section titles are headings; language and
  theme options expose the checked state; menu rows are buttons; the avatar initials are not read out.

Asserted in the test: reading order of schedule (day view), reviews list, review details, profile
band, help/company/my-data headings and language choice; labels of photos, arrows and day cells.

## Findings in the app, not fixed (need a visual change)

Profile band gradient, lightest stop `#059669` (white on it is 3.77:1; passes 3:1 for the large bold
title and name only):

- specialty line (white 85%) and completed-jobs line (white 90%) are small text below 4.5:1;
- the white 12 px status text on the `#34D399` pill is below 3:1.

The ratios are asserted as still failing in the test. The gradient and pill are reference colours, so
changing them needs an owner decision. The count badge over photos (white on black 54%) passes even on
a white photo.

## Remaining / not covered

- Reading order of the remaining screens (week/month order below the day cells, disputes,
  notifications, estimates, security/passkey/devices, app settings) is not individually asserted.
- Subtitle on the `ProfileGreenScaffold` band and the caption pills over photos: contrast not computed.
- Brand mark is labelled `ZANGAR` and the reviews state illustration is silent (asserted); other
  illustrations are not individually asserted.
- Device-only: TalkBack and VoiceOver focus order, swipe navigation, live-region behaviour of
  snackbars/errors, switch/button announcements per platform, Switch Access, font-scale 200% on a
  real device, Reduce Motion.
