# ZANGAR Pro V3 — audit, round 2

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page **V3 — Pro** (`81:237`). Design only: no other page, shared
component, registry entry or app code was changed, nothing was committed, no Flutter tests were run.
The current logo is kept (the new one is not approved).

## Counts

551 frames.

| Group | Frames | Where |
|---|---|---|
| RU light base screens | 122 | sections 2–12 |
| Active-job exploration variants A/B/C (RU only, not updated in this round) | 3 | section 1, `81:6806` |
| Dark | 122 | sections "… — Dark", x = 4200 |
| KK | 122 | sections "… — KK", x = 8400 |
| EN | 122 | sections "… — EN", x = 12600 |
| 320x568, 360x800, 412x915 (10 key screens each) plus 10 KK at 320x568 | 40 | `93:177063` |
| 200% text, 10 key screens | 10 | `93:180933` |
| Tablet 800x1280, 10 key screens | 10 | `93:254784` |

Key screens: Today accepted, Today en route, Today urgent assignment, job details, collect money, chat,
estimate editor, schedule day, income, profile.

`screens-pro.md` is now stale: it says 146 frames, its Dark and KK node IDs and its section 13 point to
frames that were replaced by the full Dark/KK/EN sets above. RU base node IDs are still valid.

## Changes

- **Today:** header carries the online toggle ("На линии" / "Перерыв"); a compact strip restores the day's
  figures (payments today, in work, assigned, done; Beauty: payments, active, new, done). The strip sits
  above the primary action and does not push the active job down. Not shown where there is no data
  (loading, error, offline without cache).
- **Job details** (`81:12866`): essentials and the primary action fit 390x844 without scrolling.
- **Main since the first screens:** no functional change in the Pro app itself. Added the state for the
  backend's `503 direction_unavailable` (#1060), `91:74601`. #1050 maps to the existing account states.
- **Data fixes:** client initials, years of experience, availability toggle state, income row subtitle.
- **Layout and accessibility fixes:** targets raised to 48 (chips, segments, online label); invisible or
  weak labels fixed (armed slide action, other-month days, button icons); 5px overflow on Today
  accepted/arrived; reflow fixes at 320 and 200%; truncation lifted in size specimens; Kazakh Beauty
  accept button shortened to "Қабылдау"; tablet status tag no longer stretched; scroll set on the 30
  specimen bodies whose content is taller than the screen.
- **Stale frames removed:** old Dark and KK Today frames and the old 14-frame section 13.
- **Localisation:** 614 RU strings; 173 taken from the Pro app's strings, the rest translated by hand. In EN
  only the language names "Русский" and "Қазақша" remain Cyrillic (intentional).

## Follow-up fixes from screenshot review

- **Today at 320x568 (RU and KK) and at 200% (RU):** the job card used to be cut by the slide button. These
  nine frames now use a compact card (status, number, time, service, address, then route, chat and call), the
  stage bar and a "more" hint that scrolls to the rest (client, photos, next job or location toggle, day
  figures, direction chip). In the resting state nothing is cut and route is reachable. The urgent assignment
  keeps its card with accept and decline, with a hint to the client photos. Once scrolled, the viewport
  edge can cross a block, as in any scroll view.
- These layouts are detached local frames. The compact card and the hint are not library components; the
  owner of the shared components would need to add them before the app can follow this design.
- **Today and job details at 360x800:** tightened so the content fits without scrolling.
- **Profile:** space added under the verification and rating tags.
- **Schedule date strip:** equal side margins. At 320 it shows five days instead of six.
- **Route map (Dark frame):** dark colours applied as overrides on that frame's map instance. The
  shared `V3/Map` component still has no dark variant.

### Remaining cut specimens (second follow-up)

The 15 other specimens with a block cut at the fold now rest on whole elements. Sticky primary actions were
and remain visible. What was traded for it:

| Screen | Change | Hidden at rest, reached by scrolling |
|---|---|---|
| Collect money 320 (RU, KK) | payment chips in one wrapping group, amount 36px | the "client marked payment" notice; the hint repeats its first words |
| Collect money 200% | two-column chips with 2px side padding (labels are tight) | the same notice |
| Job details 200% | route moved into the job card; divider removed; order number shortened; time 50px instead of 64px | reschedule, photos, client note, report a problem |
| Estimate editor 320 (RU, KK) | section header 40px high | third line, add line, totals; the hint shows the total |
| Estimate editor 200% | hint only | third line, add line, totals; the total is not shown at rest |
| Schedule day 320 RU, 200% | hint only | two of the three orders, company schedule note, history |
| Income 320 (RU, KK), 200% | hint only | pending confirmation and the operations list |
| Profile 320 (RU, KK), 200% | hint only | the lower menu rows |

### Third follow-up

- **Brand on Today:** the large "Сегодня" title is replaced by "ZANGAR Pro" and the weekday with the date, as
  `_HomeBrand` does in `apps/zangar_pro/lib/shell/pro_shell.dart` (98 headers: RU, Dark, KK, EN, sizes, 200%,
  tablet, states, Beauty). The tab label still says "Сегодня". As in the app, brand text grows at most 1.2x at
  200%. Deviations: Golos Text is used; at 320 the brand is 18–19px instead of 24px; on the three KK 320
  frames the date sits on its own line under the title row, and card spacing there is tighter. Variants A/B/C
  keep the old header.
- **200% payment chips:** this was reported as fixed here and was not (see the fourth follow-up).
- **320 confirm button (RU, KK):** the icon is removed so the label has side margins.
- **Income operations:** latest first in all 14 income frames, matching the app, which sorts by
  confirmation time, newest first (`income_screen.dart`).

### Fourth follow-up

- **200% payment chips:** the third follow-up claim was false. The 165px columns had a 20px gap, but the
  outlined pill inside each column hugged its text and was wider than the column (up to 180px), leaving about
  6px between "POS-карта" and "Удалённо" and running 7px past the right margin. The script compared text with
  its parent only and the screenshot was too small to show it. The pill now fills its column with 8px side
  padding; verified on a 1x screenshot of `93:181837`.
- **Today header, two rows:** row 1 is brand and date with the bell; row 2 is the direction selector (where
  the screen has one) on the left and the online label with its toggle on the right. 98 headers in all
  variants. On KK 320 the date is back under the brand. To fit two rows at 320, the four job specimens (RU
  and KK) lost the "Этап N из 5" caption: the step moved into the card header as "1/5" and the 5-segment bar
  stays; card spacing is tighter. The caption remains at 390, 360, 412, 200% and tablet.
- **Same defect class, found by a new container-overflow check:** Kazakh collect-money and amount-changed
  chips ran past the right margin (now wrap); the Beauty calendar date strip had unequal margins (RU, Dark,
  KK, EN); profile rating tags at 320 passed the margin by 6px (tighter padding).

## Script checks (final state, after the last edit)

| Check | Result |
|---|---|
| Frames / text nodes / reactive targets | 551 / 8153 / 2992 |
| Targets under 48 | 0 |
| Placeholder text | 0 |
| Text outside the frame or its container | 0, except 49 street labels inside cropped map art |
| Content hidden under the dock or footer, 390x844 frames | 0 |
| Specimens that need scrolling (scroll enabled) | 27 |
| Today specimens with a block cut at the fold | 0 |
| Other specimens with a block cut at the fold | 0 |
| Job or request card content outside its card | 0 |
| Today header content past its edges | 0 |
| Children past a non-clipping auto-layout parent (new check) | 3, the horizontal client photo strip below the fold on the urgent 320 frame |
| Button content closer than 8px to its side edges | 0 |
| Overlapping top-level blocks | 0 |
| Contrast below WCAG AA | 12, all disabled buttons (2.8 light, 3.36 dark); inactive controls are exempt |
| Ellipsis truncation (measured estimate, run before the last tablet alignment and these follow-up fixes) | 0 |
| Flow starting points / frames reached | 32 / 551 |
| Dead-end frames / broken destinations | 0 / 0 |

The scripts check only what is listed: overlap is tested between top-level blocks, not every pair of
layers, and background for contrast is inferred from the nearest solid fill.

## Visual inspection

Every section was screenshotted and looked at: RU, Dark, KK, EN and the three specimen sections. This was
done per section at roughly 0.4–0.6 scale, not frame by frame at 1x, so small defects (a few pixels of
alignment, a weak icon) can have been missed. A few small fixes made after the section screenshots were
checked by script only (200% label height). After the follow-up fixes, the nine rebuilt Today frames, the
three 360x800 frames, the dark map and samples of profile and schedule were screenshotted again; the other
frames that received the same profile or strip change were checked by script only. The scrolled state was
viewed on two temporary copies (320 en route, 200% accepted); the scroll hint itself was not tried in
presentation mode. In the second follow-up all 15 reworked specimens were screenshotted; schedule 320 KK
had no cut and was left as it was. In the third follow-up the specimen and tablet sections, the RU, Dark
and EN Today sections, RU and KK states, RU income and the changed button, chip and KK 320 frames were
screenshotted; other frames with the new header or income order (Dark, KK and EN copies elsewhere, Beauty)
were checked by script only.

In the fourth follow-up all Today headers were screenshotted: the 80 phone frames (20 each RU, Dark, KK, EN)
as cropped contact sheets at about 0.55 scale, and the 18 specimen, 200% and tablet frames whole at 0.45–0.6.
The 200% money frame was viewed at 1x; the KK money, Beauty calendar RU and EN and 320 profile frames at
0.8–1x. The Dark and KK copies of the calendar strip were checked by script only.

## Remaining

- Job details at 320 (RU, KK) and schedule day at 320 KK scroll without cutting anything but have no "more"
  hint.
- At 200% and 320 little fits above the fold on schedule, income and estimate; a denser large-text layout
  would need its own component design.
- At 200% the compact card still takes most of the screen; client name and photos need a scroll.
- In 200% frames large display text is scaled 1.4x and nav labels 1.3x, not 2x (modelled on non-linear
  text scaling).
- Loading and error states use the library app bar; the title sits about 3px differently.
- Variants A/B/C do not have the new header; they are a historical comparison.
- The tablet rail is a local construction, not a library component.

## Not verified

- Presentation mode was not run (not possible from this session). Flows are verified only as a graph of
  reactions.
- Slide-to-confirm is prototyped as a tap. The "states tour" flows and specimen flows are artificial tap
  chains, not product navigation.
- Dark, KK and EN are clones of the RU base; size, 200% and tablet specimens are RU light only (plus KK at
  320). 200% and tablet frames use detached instances and will not follow component updates.
- KK and EN translations have not been reviewed by a native speaker.
- No device, screen reader or user testing; nothing about the Flutter implementation is claimed.
