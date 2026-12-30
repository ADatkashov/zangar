# ZANGAR Product Design V3: visual direction

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page `V3 — Exploration` (`63:81`). Status: design exploration, not yet
prototyped, not implemented, not tested with users. Scores below are the lead designer's expert judgement.

## Directions explored

| | A "Dala" (warm editorial) | B "Aurora" (vivid super app) | C "Tegis" (precise) |
| --- | --- | --- | --- |
| Type | Literata + Onest | Geologica + Onest | Golos Text |
| Colour | ivory, ink plum, violet, apricot | lilac, violet-to-pink gradient, tints | white, stone, near-black, one violet |
| Shape | 22-30 radii, rings, pill buttons | 24-28 radii, bento tiles | 8-16 radii, hairline rows |
| Depth | soft shadows | shadows and gradients | flat, 1 px lines |
| Imagery | full-bleed photography | 3D objects | cropped photography |
| Navigation | floating dark pill, one label | tab bar with filled indicator | tab bar with line indicator; Control top bar |

| Screen | A | B | C |
| --- | --- | --- | --- |
| Client home | `64:3` | `64:638` | `66:437` |
| Client service and booking | `64:98` | `64:738` | `66:542` |
| Pro active job | `64:185` | `66:13` | `67:26` |
| Business today | `64:274` | `66:109` | `67:124` |
| Control overview, 1440 | `64:393` | `66:208` | `67:218` |

## Criteria and scores (1-10)

| Criterion | Weight | A | B | C |
| --- | --- | --- | --- | --- |
| Beauty and brand character | 25 % | 9.5 | 8.5 | 5.5 |
| Hierarchy and clarity | 20 % | 8 | 7 | 9 |
| Speed to the goal, one-handed use | 20 % | 7.5 | 7.5 | 9 |
| Legibility and accessibility | 15 % | 7 | 7 | 9 |
| Fit across all four apps (density, tables) | 10 % | 7 | 6.5 | 9.5 |
| Long strings (KK) | 5 % | 7 | 7 | 9 |
| Flutter implementation cost | 5 % | 7 | 6 | 9 |
| **Weighted total** | | **7.93** | **7.38** | **8.18** |

## Decision: C as the system, with photography in Client

C wins, but narrowly, and it loses clearly on beauty, which is the owner's main complaint. So C is adopted as the
shared system (type, colour, shape, navigation, density) for all four apps, and the Client app takes A's one
strongest asset, warm photography: a photo hero and photo category cards. This tuned layer is shown in the three
frames below. It was not scored as a fourth direction; the owner should compare it with A's home (`64:3`) before
C is rolled out to more screens.

| Chosen Client home | Node |
| --- | --- |
| Light, RU | `68:58` |
| Dark, RU | `68:155` |
| Light, KK | `68:252` |

Why not A: the floating pill hides content and leaves three tabs as unlabelled icons; the serif and ivory suit
Client better than Pro, Business tables or Control. Why not B: gradients and tinted cards compete with each
other, density is low for work apps, and 3D icons need a full custom set to stay consistent.

## Tokens

### Colour

| Token | Light | Dark |
| --- | --- | --- |
| `bg` | `#FFFFFF` | `#111015` |
| `surface` | `#F4F3F0` | `#1D1C23` |
| `ink` | `#121116` | `#F4F3F7` |
| `inkMuted` | `#5D5A66` | `#ADA9BA` |
| `primary` | `#4C32BF` | `#B3A2FF` |
| `onPrimary` | `#FFFFFF` | `#1C1250` |
| `inverse` (live order, swipe action) | `#121116` | `#2A2545` |
| `onInverse` / `onInverseMuted` | `#FFFFFF` / `#C9C6D2` | `#FFFFFF` / `#C9C3E6` |
| `divider` (decorative) | `#E3E1DC` | `#302E39` |
| `controlBorder` (input and chip outline) | `#8A8693` | `#6E6A7C` |
| `success` fg / bg | `#14603F` / `#E2F2EA` | `#8FE0B8` / `#12321F` |
| `warning` fg / bg | `#8A3F00` / `#FBEEDF` | `#FFC78A` / `#3A2408` |
| `danger` fg / bg | `#94191F` / `#FBE5E5` | `#FFB0B0` / `#3D1518` |
| `info` fg / bg | `#3B23A0` / `#ECE8FB` | `#C9BCFF` / `#251D4D` |

Contrast (WCAG formula): body and muted text 6.07:1 or higher on `bg` and `surface` in both modes; `primary` as
text or button 7.5:1 or higher; status pairs 6.5:1 or higher; `controlBorder` 3.55:1 and 3.62:1 on `bg`.
`divider` is 1.31:1 and must never be the only boundary of a control. The exploration frames use `divider` on
unselected time chips; use `controlBorder` there in the next iteration. Text over photos needs the bottom scrim
(`#0E0B1A` 12 % to 84 %); check it per photo.

### Type (Golos Text, OFL; Kazakh glyphs checked in Figma)

| Style | Size / line | Weight | Use |
| --- | --- | --- | --- |
| `display` | 46 / 50, -2.5 % | Bold | one key number or status |
| `headline` | 30-32 / 34-38, -2.5 % | Bold | screen question, service title |
| `title` | 19 / 24, -2.5 % | Bold | section |
| `subtitle` | 16-17 / 22 | SemiBold | row and card title |
| `body` | 15 / 20 | Regular | text |
| `label` | 14 / 19 | SemiBold | actions, chips |
| `caption` | 13 / 18 | Regular | secondary |
| `micro` | 11.5-12 / 16 | Regular, SemiBold | tab labels, table heads |

The tenge sign must be verified in every bundled font weight: some Figma renders of Onest SemiBold dropped `₸`.

### Shape, space, elevation

- Radii: 8 status tag, 10 chip and thumbnail, 12 input, button, card; 16 photo hero; pill only for avatars.
- Spacing (4 base): 4, 8, 10, 12, 16, 20, 24, 32. Phone margin 20, Control gutter 24.
- Elevation: flat by default, 1 px `divider` separates. Shadow only for overlays (sheets, menus, dialogs):
  `0 12 32 -4 rgba(18,17,22,0.12)`; in dark use a lighter surface instead.
- Targets: 48 dp minimum; primary action 56 dp in the bottom zone.
- Icons: 24 px grid, 1.6 stroke, 2.2 when selected.
- Adaptive: bottom tabs on phones; rail from 600 dp; Control top bar with a detail side panel from 1280.

### Motion

| Token | Value | Use |
| --- | --- | --- |
| `fast` | 120 ms, ease-out | press, chip, tab indicator |
| `base` | 220 ms, `cubic-bezier(0.2, 0, 0, 1)` | sheets, expand, status change |
| `page` | 320 ms, same curve | push and shared photo (card to detail) |
| `confirm` | spring, damping 0.8 | swipe-to-confirm release, success check |

Reduced motion: replace movement with a 120 ms fade. Swipe-to-confirm (Pro) must also work by screen reader
activation and keyboard, with haptic feedback on completion.

## Imagery

Raster images were generated with `gpt-image-2.5-flare` through Figma (section `63:95`), using Figma AI credits
of the existing plan; no purchase was requested. They show no identifiable person. Several came out closer to
flat illustration than to photography (faucet, electrician, air conditioner), and the set should be made
consistent before production. Usage rights for shipping them in the apps need to be confirmed. Category and
service images in the real apps must come from the catalogue (Control uploads), not from bundled mock-ups.

## Data and backend checks before Flutter

Names, numbers, prices and orders in the frames are sample data. The following were not verified against the API
and must be checked; where absent, hide the element or document a backend change:

- Client: ETA "18 min" on the live order; "from" price per category; reviews and masters tabs on a service;
  slot preview on the service screen (slots endpoint exists, carrying the chosen slot into checkout is app work).
- Pro: ETA and distance, entrance and floor fields, client comment.
- Business: specialist count in the team row.
- Control: search by phone, KPI "in work", inline dispute excerpt in the side panel. Figures there are
  sample-based (latest 200 orders, 500 payments), as in the current app.
- Beauty is not shown: it is not activated in Production.

## Open items

- Only Client home has dark and KK variants; no EN frames, no 200 % text check, no prototype links yet.
- Frames use raw values; no Figma variables, styles or components yet.
- On the KK home the pay-after-work banner falls below the fold (scrolls), as expected with long strings.
