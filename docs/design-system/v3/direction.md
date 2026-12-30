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

## Lead decision (2026-12-30): one identity, two expressions

This refines the decision above and replaces "C for all four apps with photography in Client".

| | Client: warm (from A "Dala") | Business, Pro, Control: precise (C "Tegis") |
| --- | --- | --- |
| Background | warm ivory, white cards, plum ink | white, stone, near-black ink |
| Shape | card 22, control 16, photo 24, pill chips | 8-12, hero 16, chips 10 |
| Depth | soft card shadow | flat, 1 px lines |
| Character | large photography, `display-xl` headlines, category circles | dense rows, large time and amount, tables |
| Navigation | docked bar, tinted pill on the active tab, all tabs labelled | docked bar with line indicator; Control sidebar and top bar |

Shared by all: brand violet, the Z mark and wordmark, Golos Text, spacing, status system, icons, component set.

A's faults are fixed: the floating navigation is replaced by a docked bar that never covers content, and the hero is
152 px (was 312) so search, categories and the live order are above the fold at 390x844. C's clarity is kept for
lists and checkout. A's serif (Literata) is dropped to keep one type family.

Control uses a grouped sidebar on desktop, per `research-control.md`, with the top bar for search and direction.

## Tokens

The source of truth is now the Figma variables (`V3/Color` with Client Light, Client Dark, Work Light, Work Dark;
`V3/Shape` with Client, Work; `V3/Space`), text styles `V3/*` and effect styles `V3/elevation/*`. Component names and
usage: `components.md`.

### Colour (light / dark)

| Token | Client | Work |
| --- | --- | --- |
| `bg` | `#FBF8F3` / `#141118` | `#FFFFFF` / `#111015` |
| `surface` | `#FFFFFF` / `#201C27` | `#FFFFFF` / `#1A191F` |
| `surfaceAlt` | `#F3EEE7` / `#2A2532` | `#F4F3F0` / `#23222A` |
| `ink` | `#201A2E` / `#F7F3F8` | `#121116` / `#F4F3F7` |
| `inkMuted` | `#625A6E` / `#B5AEC0` | `#5D5A66` / `#ADA9BA` |
| `primary` / `onPrimary` | `#4C32BF`, `#FFFFFF` / `#B3A2FF`, `#1C1250` | same |
| `accent` (rating, badge; not text) | `#C9661A` / `#FFB46B` | `#B4570F` / `#FFB46B` |
| `controlBorder` | `#8A8390` / `#7A7389` | `#85818E` / `#757184` |

Contrast (WCAG formula, computed for all four modes): text pairs used by the components are at least 5.67:1;
`controlBorder` and `accent` are at least 3:1 on `bg` and `surface`. `divider` is decorative only. Disabled colours
are exempt and low contrast. Text on photos needs the scrim; check it per photo.

### Space, targets, motion

- Spacing: 2, 4, 8, 10, 12, 16, 20, 24, 32, 40, 48. Phone margin 20, Control gutter 24.
- Targets 48 dp minimum on touch; primary action 56 dp. Control sidebar and table controls are 36-40 px (pointer).
- Icons: 24 px grid, 1.6 stroke.
- Adaptive: bottom tabs on phones; rail from 600 dp; Control sidebar from 1200, detail side panel from 1280.

| Motion token | Value | Use |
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

- No screen set yet in the refined direction; reference assemblies only (`components.md`). No EN frames, no 200 %
  text check, no prototype links.
- The V3 variables and styles are not exported to `tokens.json`; that is a separate step before Flutter.
- The V3 logo uses the Z mark drawn in the apps with a Golos wordmark; the owner has not approved a logo asset.
