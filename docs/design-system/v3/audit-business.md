# ZANGAR V3 Business audit (round 2)

Date: 2026-12-30. Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Business` (`81:238`).
Design only: no app code, registry, shared component or other page was changed, and nothing was committed.
The new logo is not approved and is not used; the current Business mark stays.

## Frames

| Set | Frames |
| --- | --- |
| RU light | 152 |
| Dark, KK, EN (each a copy of all 152) | 456 |
| Sizes: 320x568, 360x800, 412x915, tablet 1194x834 for 11 key screens | 44 |
| 200% text, 11 key screens | 11 |
| Comparison options outside the prototype (023, 024, 062, 062b) | 4 |
| Total | 667 |

Key screens: 002, 020, 030, 034, 040, 060, 070, 090, 110, 112, 140.

## Design changes

- Direction switch: the small dropdown is replaced by a two-segment control "Дом и ремонт / Красота" on root
  screens. It is for companies that have both directions. Beauty is not activated in Production.
- Schedule: one lane per master, including "Без мастера", for home services and salon. Added selected-master
  view (069), salon month (176) and a comparison option (062b). Day/week/month are chips.
- Features added to the designs: city choice when the company profile has no city (106, 107), message to
  support after a rejected application (012, 013).
- Money screens show "Комиссия ZANGAR 0% · 0 ₸" as a separate line (037, 112, 116, 153, 172), so a future
  non-zero commission fits without a layout change. Payments are direct to the company.
- Sheets and dialogs sit over the real underlying screen. Photo placeholders use existing V3 image assets.
- Smaller fixes: moderation timeline (009), support action (010), warning icons (063), month header (064),
  truncated agenda rows (060, 065, 068, 069), 100 placeholder photo, status tags.
- KK/EN fixes after visual review: salon avatar initial translated as a word (153), untranslated street (075),
  language button (002), dialog button "Sign out" instead of "Leave" (208), selected language (132, 209),
  salon initials (171 EN).
- 200% text and 320x568: sheet actions on 040 were below the fold and are now pinned. At 200%, list rows that
  ran off the frame and 40 px buttons were fixed.
- Prototype: 176 hotspots on small text layers moved to their rows. 20 flow starts that pointed at size and
  200% frames and 4 empty stray frames were removed.

## Second fix pass (defects found on the screenshots)

The first version of this audit reported these frames as passing. The script checks did not test whether the
main action was visible or whether schedule blocks were readable, and thumbnail review missed both.

- Today, all sizes and variants: the urgent request (salon: the new booking) now comes first and the figures
  follow it. Accept/Confirm and Decline are above the tab bar on every frame that shows the card, including
  320x568. Today screens with no pending request keep the figures first.
- Today at 200%: the direction switch is now horizontal (also on 030, 060, 070 and 110), the card spacing is
  tighter and Accept is above Decline. On the salon card the line "Ждёт подтверждения" is hidden at 200%;
  the "Новая" tag stays.
- Schedule: each lane has its name above a full-width track, and each block is labelled with its start time
  (full range when it fits). Narrow blocks show the hour only; narrow blocks are widened to a minimum, so
  their width is not exactly the duration. A block shows no service or client name: the list below does.
- Date strips and hour scale: nothing is cut at the right edge. Days that do not fit are hidden (six at 390,
  five at 320, four at 200%); the strip does not scroll in the prototype.
- Master cards in the accept and assign sheets: the day bar is inside the card with side and bottom padding.
  Sheets that grew were re-anchored to the bottom.
- The grey salon block failed contrast with its new label (3.46) and got a darker fill (lowest block label
  now 4.87).

## Third fix pass (second screenshot review)

- Today: the brand header is back and is text only, as in the app's `DashboardHeader`: "ZANGAR Business",
  date and city, notifications. It replaces the "Сегодня" title in the same height, so the urgent request did
  not move down. The app's profile button is not in this header; settings stay under the Business tab.
- Schedule: every block shows a full time (14:00, not 14), lanes are lower, and blocks are widened to fit the
  text where needed.
- Cut content: where the tab bar, footer or sheet buttons cut through text, a cue bar now starts at a clean
  line or row boundary ("Ниже ещё: N" / "Прокрутите ниже", translated in KK and EN) and the container scrolls
  vertically in the prototype.
- Accept sheet at 320x568 and 200%: all three masters now fit above the buttons. To make room, the day-bar
  legend and "сегодня" in the master line are removed on those two frames, and avatars are hidden at 200%.
- 200%: status tags have a centred, larger icon.
- The selected master's avatar now has its own surface fill at every size, so it stays visible.

## Fourth fix pass

- The first header used the clover mark with a BUSINESS pill; it is replaced with the text header.
- Today at 320x568 (020, 140): the four figures are one compact row above the tab bar, with smaller text
  (11 px labels). Request cards are tighter there.
- Today at 320x568 and 200% (020, 140): a "Ниже ещё" cue marks the content below. At 200% "Новая заявка" is
  hidden to make room. Other sizes rely on the next row showing above the tab bar, or on the cue added in the
  third pass.

## Removed frames

022, 021, 026, 036, 041, 061, 111, 141, 145 were removed from the page as superseded by the generated
variants. They came from round 1; Figma version history can restore them.

## Checks, rerun after the last edit

Rerun on 667 frames after the last change of the fourth fix pass.

| Check | Result |
| --- | --- |
| Text contrast, WCAG AA (disabled controls excluded) | 0 failures, 0 unmeasured |
| Text running off a frame horizontally | 0 |
| Text overlapping text | 0 |
| Default placeholder strings | 0 |
| Sheet buttons hidden below the fold | 0 |
| Primary and secondary request actions below the tab bar | 0 |
| Date chips cut at the right edge | 0 |
| Schedule block labels outside their block, or without minutes | 0 |
| Text cut through by the tab bar, footer, cue bar or sheet edge (body and sheets) | 0 |
| Truncated text (measured in the first pass only) | 0 |
| Cyrillic in EN | 4, all language names on 132 and 209, intended |
| Targets under 48 px (hotspots and controls) | 6 per variant in the 152-screen sets, 0 elsewhere |

The six small hotspots are prototype triggers on text or a tag: 009, 020, 035, 040, 081, 140.

Prototype, per variant: 487 navigate and 132 back reactions, 15 flow starts, 0 missing or cross-variant
destinations, 0 frames without a reaction, 0 frames unreachable from the flow starts. "Back" reactions were
counted, not simulated.

Visual review of the fourth pass: Today 320 (both directions), 200% (both), 390, dark, salon EN, tablet and
the accept sheet in KK.

Visual review of the third pass: a sample (Today 390, dark, KK, 320, tablet, 200%; schedule 390, 320, salon
EN, 200%; accept sheet 390, KK, 320, 200%; cue bars on 005, 030, 060, 090, 112, 140 size or 200% frames), not
every changed frame.

Visual review of the second pass: a sample of changed frames was re-screenshotted (Today 390, 320, tablet,
200% and KK; accept sheet 390, dark, EN, 320, 360, 200%; assign sheet; schedule 390, salon, dark, KK, 320,
tablet, 200%; 052, 069, 081; 030 and 110 at 200%), not every changed frame.

Visual review of the first pass: all 152 screens in each of RU, dark, KK and EN as screenshot sheets at thumbnail scale, plus
the size and 200% sections. Small defects can escape that scale. Of the last KK/EN fixes only 153 and 132 were
re-screenshotted.

## What remains

- Support: the app has a support message only for a rejected applicant. Help in settings (209) says support
  chat is not connected, which matches the app. A working "write to support" for connected companies needs
  product and backend work.
- Long forms and lists continue under the pinned footer or tab bar. Vertical scrolling is set only on frames
  that carry a cue bar.
- At 200% tab labels grow less than body text.
- The cue bar is a static layer drawn per frame: it does not disappear when the prototype is scrolled to the
  end, and in Flutter it needs a real scroll-position indicator.
- At 200% the orders list (030) shows only the search field and filter chips on the first screen, and the
  schedule shows under two lanes.
- Size and 200% frames are static layouts without a prototype. 200% frames use detached instances, so
  component updates do not reach them.
- `screens-business.md` still describes the earlier schedule and frame count.

## Not verified

- Presentation mode: it cannot be run from these tools.
- KK and EN wording: not reviewed by a native speaker.
- Non-text contrast (icons, borders, chart bars).
- Behaviour in Flutter: font scaling, reflow and devices. Nothing was run on a device.
- Image rights: the photos are AI generated and unconfirmed (see `imagery.md`).
- Figures on the screens are illustrative; no backend data is connected.
