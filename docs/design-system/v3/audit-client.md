# Design V3, Client: audit of the Figma page (round 2)

Date: 2026-12-30. File `7kPoFF8gwuCOJSOe2rkZzU`, page "V3 — Client" (`81:229`).
Only this page was edited. No shared components, registry, app code or commits.

## Frame counts

| Set | Sections | Frames |
| --- | --- | --- |
| Light, RU (base, includes the simulated-states index) | 01-12, 14 | 123 |
| Dark, RU | 15 | 123 |
| Light, KK | 16 | 123 |
| Light, EN | 17 | 123 |
| Sizes and large text: 8 key screens at 320x568, 360x800, 412x915, 834x1194 and 200% text | 18 | 40 |
| Total checked | | 532 |

Section 13 (6 rejected variants) was not translated or audited. There are no dark KK or dark EN
frames: dark mode is a variable mode and was checked in RU only.

Key screens in section 18: Home, Services, Service details, Checkout, Order hub, Orders, OTP, Profile.

## Owner decisions

- Bottom tab stays «Сервисы»; the Services screen is a hub (search, directions, categories).
- Home has direction blocks. Production frames show only «Дом и ремонт»; «Красота» appears only in
  frames marked DEV. Beauty is not activated.
- One checkout screen (comparison below).
- FAQ keeps «Написать в поддержку». Only the design was checked, not that the app action works.
- Current logo kept: the Home header now shows the slanted "Z" that `ZHomeHeader` (`ZangarLogo`) draws in
  the current Client app. Splash, sign-in and logged-out keep the gem, as those screens do in code. The
  header uses the `Logo/Proposed V3` Client component (same geometry as the painter); its name is now
  misleading and the shared `V3/Logo` set was not edited.

## Checkout: current Flutter against V3

Start: Home, saved address exists. Counted from `apps/zangar_client/lib/checkout/`, not timed with users.

| | Current Flutter | V3 |
| --- | --- | --- |
| Path | service card, order, date/time pill, slot in sheet, next, address field, saved address, next, send | service card, choose time and order, slot, send |
| Taps | 9 | 4 |
| Checkout screens / sheets | 3 / 2 | 1 (+1 order placed) / 0 |
| Urgency, materials | details screen | same screen, +1 tap each |
| Description, photos | details screen | one row, +1 tap to open |
| Address: entrance, floor, apartment, comment, save | address screen | kept (address form frame) |

Payment method: the current app and booking submit have no payment method at checkout (it is chosen
after the work: Kaspi QR, cash, POS, remote). V3 therefore shows a read-only row and an information
sheet, not a selector. Saving a preference at checkout would need a backend change.

## Main fixes in this round

- Home: direction cards added, weak hero headline over the photo removed, stronger gradient under
  text on photos. Services hub redesigned, plus a DEV variant with both directions.
- Service details: "what's included" block visible; top scrim strengthened for the status bar.
- Checkout: urgency, materials and payment rows; wallet icon on the payment row.
- Prototype: reactions wired, 16 flow starting points (4 flows in Light, Dark, KK, EN), index of
  simulated states, result states for photo update, ending sessions and "show more".
- 24 section-header actions made tappable on the whole header; 64 transparent 48x48 hotspots added over
  other small targets.
- Read-only phone on Edit profile raised from the disabled colour to the secondary text colour.
- EN and KK: phone format, filter "To", "Favourites", "Send request", "Sign out", language row and
  selected radio now match the frame language.
- Small widths and 200% text: days, slots, categories, segmented control, price bar, OTP, buttons and
  order cards reflow. Overflowing chip rows scroll or wrap.
- Real photos and map components in place of placeholders (see `imagery.md` for sources).

## Defect pass after screenshot review

The first version of this audit reported these frames as fine; they were not.

| Defect | Fix |
| --- | --- |
| Header drew the gem, not the current mark | 31 Home headers swapped, all languages, themes and sizes |
| Pale shape behind the favourite button | It was the chrome tap handle in the photo, not a layer. Photo re-cropped on the 9 frames using it |
| Home 320x568: category labels under the tab bar, circles touching | Shorter direction card, smaller circles (detached in that frame), label 11.5 |
| Home 200%: search hint wrapped, header crowded, tab labels at the edges, dark sliver above the bar | One-line hint with ellipsis, 64 px header, inset tabs at 13 px, spacing moves the next heading below the fold |
| Services: last row against the tab bar | Tighter spacing in the 4 language/theme sets and 360x800 (category cards detached there) |
| 4 "Send" buttons with no target behind the payment sheet | Price bar hidden under the sheet (it was fully covered) |

The 58 frames these fixes touched were re-shot together and viewed at half size.

## Script checks (rerun after the last edits)

| Check | Result |
| --- | --- |
| Content past the frame width (horizontal scroll and map internals excluded) | 0 |
| Clickable nodes under 48x48 | 0 |
| Overlapping body blocks, content under dock, undocked bars | 0 |
| Long content without vertical scroll | 0 |
| Placeholder strings, missing fonts | 0 |
| Broken prototype targets, frames without exit, unreachable frames (492 prototype frames) | 0 / 0 / 0 |
| Buttons without a target (392 visible, enabled buttons) | 0 |

Contrast (WCAG AA, computed from variables, solid backgrounds only):

- Below AA: disabled controls and unavailable times or days only (exempt), and the status bar "9:41"
  on 8 service photo frames, which the script measures against the page colour because the photo is a
  sibling layer. It sits on a top scrim.
- Text over photos or gradients (76 nodes) is not measured by the script. Direction cards and status bar
  got darker gradients chosen for a white photo worst case; they were not sampled pixel by pixel.

## Visual review

All base, Dark, KK, EN and section 18 frames were viewed as screenshot montages at reduced size. After
the last round of edits, Dark, KK, EN and section 18 were viewed again as montages; base light frames
were not all re-shot. The montages are small: fine typography and 1 px details were not inspected, and the defects above slipped
through them.

## What remains

- Shared components need the fixes that were only patched on this page: header action height (19 px),
  segmented control height (40 px), large-text layouts for segmented control and price bar (detached in
  section 18). Section 18 still shows 19-40 px actions, with prototype reactions removed there.
- At 320x568 and 200% text the Home category labels are set below the body text size (11.5) and tab labels
  at 13, so they do not scale with the user's setting.
- Services at 320x568 and 200% text scrolls; a row is cut at the fold there.
- At 200% text the bottom-nav labels are capped near 1.1x and the app bar title at 1.34x. Flutter has to
  implement the same cap deliberately. Long content scrolls, so less is visible above the price bar.
- Tablet: content sits in a 600 px column, but some titles and back buttons stay at the screen edge, and
  the category grid does not fill the column. It reflows but is not a designed tablet layout.
- "Change photo" leads to a simulated result; the system photo picker is not drawn.
- The simulated-states index lists English frame names in every language.
- `screens-client.md` and `qa-report.md` still name deleted frames: 81:1142, 81:1253, 81:8114,
  81:10202, 81:12005, 81:12114, 81:17225, 81:23584, 81:24025, 81:28862. Their equivalents are in
  sections 15 and 16. The documents were not edited.

## Not verified

- Presentation-mode playback: it cannot be run from the plugin API. Reactions were checked by script only.
- Real devices, Flutter rendering of these layouts, screen readers, focus order.
- KK wording: existing app strings were reused on exact match, the rest was translated by the agent and
  needs a native review. The same applies to new EN wording.
- Rights to the images (see `imagery.md`).
- Whether users find the one-screen checkout easier: the tap count is not a usability test.
