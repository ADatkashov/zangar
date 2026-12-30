# ZANGAR V3 Control audit (round 2)

Date: 2026-12-30. Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Control` (`81:6291`).
Design only: no app code, registry, shared component or other page was changed, and nothing was committed.
The new logo is not approved and is not used; the current mark stays.

## Frames

| Section on the page | Frames |
| --- | --- |
| RU light (150 desktop 1440, 19 phone 390, 1 phone "More" drawer) | 170 |
| RU dark | 170 |
| KK light | 170 |
| EN light | 170 |
| Sizes and text scale, RU light only | 27 |
| Total | 707 |

The size section covers Today (02), Disputes (03), Orders (11), Finance payments (21) and Security overview (151):
1920, 1280, 1024 and 768 wide, 390 wide (21 and 151; 02, 03 and 11 have their 390 frames in the main sections) and
200% text at 390. Dark, KK and EN variants have no size or 200% frames.

768 and 200% use the compact layout (app bar and bottom navigation), following the app: the sidebar layout needs
width 960 or more and no large text.

## Design changes

- Commissions and partner payouts stay: finance frames 145-150, the commission line in order payment (56) and the
  payouts option in the export dialog. They show Direct Payment Mode, 0% commission and no client money moved by
  the platform. 148 is labelled as an example of online mode.
- Added Security and Trust (151-158) and marketing wave 3 (159-164, names marked "pending #1064").
- Light Today and Support, larger small text.
- Reflow at narrow widths: KPI rows wrap, side panels move under the main column, the finance table drops the mode
  column at 1024 and becomes a list at 390. At 200%, chips and filters wrap, amounts move under titles.
- Added a phone "More" drawer so the phone navigation has destinations.

## Fixes found by inspection and checks

- Copy and localisation: avatar initials, multilingual data values, Beauty "bookings" wording, "Rejected" against
  "Denied" in Kazakh, language column headers, language selection, truncated KK payment column.
- Layout: finance KPI amounts cut at 390, security bars overflowing their tracks at narrow widths, chips clipped at
  200%, search placeholder cut at 1024, queue age label clipped at 200%, drawer rows below the 48 px touch target.

## Script checks after the last edit (all 707 frames)

| Check | Result |
| --- | --- |
| Overlap, truncation, touch target, contrast | 0 |
| Clipping | 32, all in the four "More" drawers, whose list scrolls vertically by design |
| Placeholder text | 3, false positives: "Title", "Subtitle", "Value" are real field labels in EN frames 88 and 99 |

Method limits: targets 48 px on phone and 36 px on desktop, checked on the main control components only. Contrast is
WCAG AA on solid backgrounds; text on photos, maps, gradients, dimmed content behind dialogs and disabled controls
is skipped.

## Prototype

- 2774 reactions in each of the four language and theme sections, each section navigating inside itself. The size
  section has 292 reactions that lead into RU light.
- Script result per main section: 0 frames without an outgoing link, 0 without an incoming link or a flow start,
  0 unreachable from the flow starts, 0 broken destinations. The 27 size frames are static references with no
  incoming links.
- Flow starts in each section: desktop sign in, phone sign in, dispute resolution, Beauty on phone, no access,
  loading and error, marketing #1064.
- Presentation mode cannot be run from the tools used here, so no flow was clicked through by a person or in the
  player. Graph checks do not prove that each hotspot sits on the most natural control.
- Not wired: the phone "Search" tab (there is no phone search screen), most filter chips and many secondary buttons.
  Some states and tabs are linked through the nearest available control, and most dialog buttons return to the parent
  screen whether they confirm or cancel.

## Deliberate deviations and open items

- The current app hides the commission and payout tabs in direct mode. The designs show them, as decided by the
  owner. Adding a commission rule is drawn only for online mode.
- The sidebar is a local component `CT/Sidebar` with the "Security and Trust" row. The shared library needs the same
  row.
- Frames marked "pending #1064" must be checked against the code once that PR is merged.
- Maps stay light in the dark theme.
- On frame 03 (RU, KK) the refund field and button sit close to the bottom edge of the scrolling column.
- Phone frames exist for 19 screens, not for every desktop screen.
- At 1024 the full 256 px sidebar is kept; a collapsed rail is not drawn.
- Not implemented in Flutter.

## Not verified

- Visual review of the 676 main-section frames from before the size work was done mostly at contact-sheet scale, so
  small defects may remain. The drawers and size frames were added later; only some were re-screenshotted after their
  last small fix.
- KK and EN texts were not reviewed by native speakers. Frame names stay in Russian.
- All names, amounts and counts are sample data.
- No user testing, device testing or screen reader check. `flutter analyze` and tests were not run (design only).
