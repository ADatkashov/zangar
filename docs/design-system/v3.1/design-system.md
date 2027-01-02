# ZANGAR V3.1 design system

Audit and fixes in Figma `7kPoFF8gwuCOJSOe2rkZzU`, 2026-12-30. Design only: nothing here is implemented in Flutter.
Pages: `V3.1 — Foundations` (`127:428520`), `V3.1 — Components` (`127:99208`). V3 pages were not edited and no existing
variable value or `V3/*` style was changed.

## One system, two expressions

| | Consumer (Client) | Work (Business, Pro, Control) |
| --- | --- | --- |
| Colour modes (`V3/Color`) | Client Light `70:0`, Client Dark `70:1` | Work Light `70:2`, Work Dark `70:3` |
| Shape mode (`V3/Shape`) | Client: card 22, control 16, media 24, sheet 28, pill chips | Work: card 12, control 12, media 16, sheet 20, chip 10 |
| Depth | `V3/elevation/card`, `overlay`, `dock` | flat, 1 px `color/divider` |
| Navigation | `NavBar/Client`, pill on the active tab | `NavBar/Pro`, `Business`, `Control` with line indicator; `Control/Sidebar`, `TopBar` |

Shared: brand violet, the Z mark, Golos Text, `V3/Space` (2 4 8 10 12 16 20 24 32 40 48), icons (24 px grid, 1.6 stroke),
status system, component set.

## What changed in V3.1

| Change | Node / id | Effect on screens |
| --- | --- | --- |
| Variable `color/accentText` (`#9A4800` light, `#FFB46B` dark) | `VariableID:167:237711` | None until used. Rule: `accent` for icons, stars, badge dots; `accentText` for any orange text |
| `SlideAction` `State=Armed`: label and thumb moved to `onInverse`, arrow to `inverse` | `127:100399` | Instances pick it up. Before: 1.25:1 (Client Dark) and 1.16:1 (Work Dark) |
| `SidebarItem` new variant `State=Focused` (2 px primary) | `167:243998` | Additive |
| Component `V3.1/FocusRing` | `167:244004` | Additive, for Control keyboard focus |
| Clean Z mark in `V3/Logo` (V3.1 copy): old `art` layer hidden, Control lockup now shows the mark | `127:99296` | All logo instances change. **Proposal, not approved** (`logo-proposal.md`) |
| `V3.1/Logo` icons rebuilt with per-app shape cues | `149:980605` | Not placed on screens |
| `Logo/Proposed V3` marked superseded | `127:100723` | None |
| Foundations: space, radius, elevation and accessibility specimens | `167:267983`, `167:268076` | None |

Component names, variant properties, layer names and text properties were kept.

## Foundations

- **Type** (`V3/*`, Golos Text): display 46/50, display-xl 38/42, headline 30/36, title 22/28, section 19/24,
  subtitle 16/22, label-lg 16/20, body and body-strong 15/21, label 14/19, caption(-strong) 13/18, micro(-strong) 12/16.
  No new text styles were needed. 12 px is the floor.
- **Radii**: tag 8, chip 999/10, thumb 14/10, control 16/12, card 22/12, media 24/16, sheet 28/20, full 999.
- **Sizes**: Button L 56, M 48; Input 82 with label; Search 56; chips, checkbox, segmented, tabs, time slot, calendar
  cell 48; toggle 52x48; list row 64 to 80; app bar 56 to 88; bottom bar 80 to 82; sidebar item 36; table rows 40/52.
- **Legacy V2 collections** (Semantic, Primitive, Theme, Component) remain in the file and are not used by V3.1.

## Component audit

Method: script over the component sets on `V3.1 — Components` (icons and logos excluded), reading text fills, nearest
ancestor fill, text styles, raw paints, sizes and layout mode; screenshots of changed nodes.

| Area | Components | Result |
| --- | --- | --- |
| Buttons, inputs | Button, IconButton, Chip, Input, Search, OTP, Toggle, Checkbox, Segmented | Auto layout, variables. Pressed state uses a raw 12% black overlay (state layer, kept) |
| Navigation | AppBar, NavBar x4, Tabs, SectionHeader, SidebarItem, Sidebar, TopBar | Pro bar has the five owner tabs. One unstyled text in AppBar, two in Sidebar |
| Cards, rows, tables | Hero/Category/Service/Order/Request/Job/LiveOrder cards, ListRow, MasterRow, KPI, TableCell, QueueItem, SummaryLine, TimelineItem | Auto layout. HeroCard headline is raw white on a gradient scrim |
| Dialogs, sheets | Dialog, SheetHeader, SidePanel, DatePicker | No gaps found by the script |
| Status, notifications | StatusTag (5 tones, icon + text), Banner, Snackbar, CountBadge, NoticeLine | Pairs 6.1:1 or higher |
| System states | State/Empty, Error, Offline, NoAccess, Loading (skeleton) | Present. They are separate components, not one variant set; kept so instances do not break |
| Scheduling, job | DayChip, TimeSlot, CalendarCell, LaneHeader, DayEvent, NowLine, StageBar, SlideAction | SlideAction Armed fixed |
| Media | Map, ChatBubble, ChartFrame | Map is not auto layout (drawing) and uses raw map colours |

**Home Services and Beauty** use the same components; there is no Beauty-only set and none is needed for tokens.
**Duplicates:** `Logo/Proposed V3` (superseded); `CT/Sidebar (local, V3 Control only)` `129:889506` on the Control page
duplicates `Control/Sidebar` and belongs to the Control stream. No other local components exist on the four app pages.
Detached or repeated frames on app pages that should become components were not searched for.

**Still missing as components:** upload tile (selected / uploading / failed), photo grid, chat send-failed state,
system passkey row states. The data and backend limits for these are in `matrix.md`.

## Component requests from the page streams (second pass, 2026-12-30)

All changes are on `V3.1 — Components`; names, existing variant values, layer names and text properties are kept.
Screens were not edited.

| Request | Done | How screens use it |
| --- | --- | --- |
| Client: text actions 19/21 px | `SectionHeader` Action and `ListRow` Trailing have a 48 px minimum height; row heights unchanged (padding 9, min height) | automatic |
| Client: Segmented 40 px | No change: the component is already 48 (segments 48). A 40 px control on a screen is a local resize | reset the instance size |
| Client: DayChip, PriceBar at large text | DayChip hugs (min 56x68); PriceBar title and meta wrap | automatic |
| Client: CategoryCircle/Card flexible and compact | Titles wrap, card children fill; new `V3.1/CategoryCircleCompact` `471:265859`, `V3.1/CategoryCardCompact` `471:265863` | swap for compact |
| Client: filled heart | `V3/Icon/heart-filled` `471:247524` | icon swap |
| Business: unselected MasterRow looks selected | Component checked: Default is `surface` with a divider outline, Selected is `primarySoft`. No change | check the screen's chosen variant |
| Business: read-only note | No new component: `V3/Banner Tone=Info` with the lock icon | replace the copied payment note |
| Business: read-only switches and rows | `Toggle ReadOnly=True`; rows: hide the chevron. Do not use 60% opacity (it fails contrast, see `accessibility.md`) | set the variant |
| Business: view and date choice at large text | `V3.1/ChipRow` `471:265829` (wraps) | instance |
| Business: hint slot in bottom sheet | `SheetHeader` properties `Show hint`, `Hint` | property |
| Pro: nav bar at large text | Labels in all four `NavBar/*` wrap and are centred; the bar grows. No separate variant | automatic |
| Pro: SlideAction alternative and large text | Labels wrap, height grows from 64; `V3.1/SlideActionWithAlternative` `471:265848` | swap |
| Pro/Control: confirm dialog | `V3/Dialog` is the confirm dialog; new property `Layout=Stacked/Row` | variant |
| Pro: JobCard, RequestCard | Number row wraps, long titles wrap; `RequestCard` property `Show price` | set false when there is no price |
| Control: collapsed sidebar, labels at 150% | `V3.1/Control/SidebarCollapsed` `471:265751`, `V3.1/Tooltip` `471:265827`; `SidebarItem` labels wrap | instance |
| Control: table | `TableCell` text wraps and rows grow, so money is not truncated. Compact density is the 40 px cell. Row focus: `V3.1/FocusRing` | column minimum widths are a layout rule: money 120, date 96, name 160 at 100%, multiplied by text scale |
| Control: side panel and menu | `V3.1/SidePanelOverlay` `471:265746` (`SidePanel` with scrim), `V3.1/Menu` `471:265737`, `V3.1/MenuItem` `471:265736` (Default, Selected, Focused, Disabled) | instance |
| Control: focus variants | `State=Focused` on Button, Chip, FilterChip, SidebarItem, QueueItem | variant |
| Control: SummaryLine link | `Type=Link`, 48 px | variant |
| Control: TopBar subtitle | `Show subtitle`, `Subtitle`; Title override kept | property |

For screen owners: Business and Pro headers draw "ZANGAR Business" / "ZANGAR Pro" as a local text frame (`127:140629`,
`127:202565`), so they do not show the mark. Replace it with `V3/Logo` to pick it up.

## Known limits

- `tokens.json` and `registry/figma-variables.json` were not updated (no code changes in this stream); `accentText`
  must be added to tokens before Flutter.
- 200% text, EN/KK long strings and tablet layouts were not tested: wrapping was set up, not verified at scale.
- Existing instances with local overrides or fixed sizes may not pick up the new wrapping; five screens were spot-checked.
- No library publish was performed.

## Large-text component changes

| Component | Behaviour now |
|---|---|
| NavBar Client, Business, Control | labels hug and never split a word; items wrap to more rows when needed |
| NavBar Pro | unchanged: its screens override label sizing, and a flexible master broke 85 of them |
| PriceBar | stacks below about 354 px wide; use `V3.1/PriceBarStacked` (815:389921) for 200% on wider screens |
| SummaryLine | value moves under the label only when both do not fit |
| Chip, FilterChip | label wraps at 320 px width, chip grows |
| ListRow, Input, AppBar, category cards | grow with text; AppBar Back/Root have `Show text action` and `Text action` (48 px) |
| `V3.1/DayChipCompact` (815:389938) | 40x68 chips for a 7-day row at 320; narrower than the 48 px rule, a recorded deviation |
| `V3.1/UploadTiles` (815:389939) | upload tiles that wrap to the next row |

## Consistency check across the four apps (ZANGAR-FIGMA-DS, 2026-12-30)

Sample of about 120 frames per app, spread evenly (3 to 10% of each page), visible layers only. Not a full audit.
Nothing was edited.

| Severity | Finding | Nodes |
| --- | --- | --- |
| P2 | KK "waiting for confirmation" has three wordings: "Растауды күтуде", "Растау күтілуде", "Жұмыстың расталуын күтеміз" | Pro `127:208793`, `1692:692701`, `127:207928`; Client `1692:866232` |
| P2 | The same status has two tones: "Растауды күтуде" is purple in Pro and amber in Client | `127:208793` against `1692:866232` |
| P3 | RU "Ожидает подтверждения", "Ждёт подтверждения", "Ждём подтверждения работ" | Pro `127:204156`, `471:334098`; Client `645:596394` |
| P3 | EN "Waiting for confirmation", "Waiting for work confirmation", "Awaiting confirmation" | Pro `127:210308`, `1692:705577`, `1692:706426` |
| P3 | Business KK completed is both "Орындалды" and "Аяқталды" | `127:152203`, `127:152793` |
| P3 | Local frames named like components (detached or hand-built): Business ListRow 9, Chip 6, StatusTag 6, AppBar 2, Segmented 2, KPI 2; Pro ListRow 12, AppBar 5, JobCard 4, Button 4; Control Chip 8, KPI 4; Client CategoryCircle 1 | `171:440373`, `127:160922`, `127:160959`, `171:401157`, `127:213234`, `127:213245`, `1937:803975`, `1937:804025`, `171:310143` |
| P3 | Text without a text style: Client 51 of 1,841, Business 185 of 2,778, Pro 280 of 2,150, Control 770 of 4,167. Family is Golos Text everywhere | Business `127:140957`, `127:160952`; Pro `127:213239`; Control `365:228549` |
| P3 | Gaps and padding off the 4 px grid outside components (2, 6, 9, 10, 14, 15) | `127:102727`, `127:142857`, `127:202350`, `127:247779` |
| P3 | Known local overrides: Pro NavBar label sizing (85 bars), Control top bar search text at 150% | `127:212683`, `365:231836` |

Text fills without a variable outside components: Client 9, Business 1, Pro 0, Control 0. Status tints themselves
matched the same light and dark pairs across the four apps.
