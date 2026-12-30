# ZANGAR V3.1 accessibility

Target: WCAG 2.2 AA. Measurements are from Figma variable values with the WCAG relative-luminance formula, 2026-12-30.
This is a design check, not a test of an app.

## Contrast, measured (Client Light / Client Dark / Work Light / Work Dark)

| Pair | Ratios | Verdict |
| --- | --- | --- |
| `ink` on `bg`, `surface`, `surfaceAlt` | 13.6 to 18.8 | pass |
| `inkMuted` on `bg`, `surface`, `surfaceAlt` | 5.67 to 8.71 | pass |
| `primary` on `bg`, `surface`, `surfaceAlt`, `primarySoft` | 6.43 to 8.59 | pass |
| `onPrimary` on `primary` | 8.35 / 7.61 / 8.35 / 7.61 | pass |
| success, warning, danger on their tints and on surfaces | 6.5 to 12.4 | pass |
| `onAccentSoft` on `accentSoft` | 6.46 / 9.30 / 6.59 / 9.60 | pass |
| **`accent` as text** on `bg` | **3.67** / 10.68 / 4.87 / 10.82 | **fail in Client Light** |
| **`accent` as text** on `surfaceAlt` | **3.37** / 8.51 / **4.39** / 8.99 | **fail in both light modes** |
| `accentText` (new) on `bg`, `surface`, `surfaceAlt`, `accentSoft` | 5.47 to 10.82 | pass |
| `accent` as icon or dot (3:1) | 3.37 to 10.82 | pass |
| `controlBorder` (3:1) | 3.18 to 4.13 | pass |
| `online` dot (3:1) | 3.58 to 10.17 | pass |
| focus outline `primary` on `bg` (3:1) | 7.88 / 8.48 / 8.35 / 8.59 | pass |
| `disabledInk` on `disabledBg` | 2.79 / 3.29 / 2.80 / 3.36 | exempt (inactive), but hard to read |
| SlideAction Armed label, before | 16.2 / **1.25** / 18.8 / **1.16** | fixed |
| SlideAction Armed label, after | 16.2 / 13.4 / 18.8 / 14.5 | pass |

Orange on screens: a script looked for text filled with `color/accent` or a raw orange on the four V3.1 app pages
(Client 8,707, Business 16,112, Pro 9,319, Control 54,945 text layers) and found none. Screen contrast is in the next
section.

Not measured: text over photographs (HeroCard, category and service images), map labels, charts, OnImage status and app
bars. Each needs a check with the real picture; keep the scrim.

## Screens, measured (ZANGAR-FIGMA-DS, four V3.1 app pages, six variants, 2026-12-30)

This replaces the earlier screen measurement, including its Business (8) and Control (54 contrast, 66 target) figures.
Pages: Client `127:102716`, Business `127:140442`, Pro `127:202323`, Control `127:245566`. Owners were still adding
frames during the run (Control grew from 3,036 to 4,738), so the numbers describe the file at the time of each pass.

### Method

- Script over every visible top-level frame (inside sections too) and every visible layer in it.
- Variant: language from the letters on the frame (Kazakh letters, else Cyrillic, else Latin); theme from the frame's
  V3/Color mode.
- Base = 390x844 or 1440x900; 150% and 200% by frame or section name; everything else = size specimen.
- Contrast: variables resolved for the layer; background composed from ancestors and earlier layers under the text
  centre. 4.5:1, or 3:1 from 24 px and from 18.66 px bold. Text over images or gradients, text covered by a later layer
  (sheets, scrims, bars) and disabled text are counted but not measured.
- Targets: every layer with a click, press or drag reaction. Under 48 is listed on all frames.

### Contrast and targets

| App | Variant | Frames (base / size / 150% / 200%) | Text layers | Contrast fails | Not measured: image / covered / disabled | Click targets | Under 48 | Under 36 | Under 24 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Client | RU light | 860 (658 / 194 / 0 / 8) | 12369 | 32 | 120 / 706 / 45 | 4157 | 0 | 0 | 0 |
| Client | RU dark | 640 (598 / 42 / 0 / 0) | 8758 | 17 | 48 / 528 / 38 | 3127 | 0 | 0 | 0 |
| Client | KK light | 637 (595 / 42 / 0 / 0) | 8973 | 16 | 55 / 608 / 38 | 3251 | 0 | 0 | 0 |
| Client | KK dark | 583 (569 / 14 / 0 / 0) | 8187 | 16 | 41 / 514 / 38 | 2909 | 0 | 0 | 0 |
| Client | EN light | 625 (583 / 42 / 0 / 0) | 8715 | 14 | 48 / 539 / 38 | 3147 | 0 | 0 | 0 |
| Client | EN dark | 599 (585 / 14 / 0 / 0) | 8338 | 16 | 41 / 479 / 38 | 2976 | 0 | 0 | 0 |
| Business | RU light | 440 (351 / 55 / 11 / 23) | 9070 | 0 | 0 / 1998 / 10 | 1672 | 0 | 0 | 0 |
| Business | RU dark | 371 (349 / 0 / 0 / 22) | 6658 | 0 | 0 / 1682 / 10 | 1665 | 0 | 0 | 0 |
| Business | KK light | 356 (337 / 0 / 0 / 19) | 6512 | 0 | 0 / 1666 / 10 | 1655 | 2 | 0 | 0 |
| Business | KK dark | 339 (339 / 0 / 0 / 0) | 5909 | 0 | 0 / 1583 / 10 | 1654 | 2 | 0 | 0 |
| Business | EN light | 355 (342 / 0 / 0 / 13) | 6333 | 0 | 0 / 1629 / 10 | 1659 | 0 | 0 | 0 |
| Business | EN dark | 344 (344 / 0 / 0 / 0) | 5942 | 0 | 0 / 1596 / 10 | 1658 | 0 | 0 | 0 |
| Pro | RU light | 268 (198 / 50 / 10 / 10) | 4277 | 0 | 1 / 233 / 11 | 1772 | 0 | 0 | 0 |
| Pro | RU dark | 269 (199 / 50 / 10 / 10) | 4236 | 0 | 2 / 233 / 11 | 1745 | 0 | 0 | 0 |
| Pro | KK light | 247 (187 / 40 / 10 / 10) | 3860 | 0 | 1 / 236 / 11 | 1608 | 0 | 0 | 0 |
| Pro | KK dark | 187 (187 / 0 / 0 / 0) | 2435 | 0 | 0 / 146 / 11 | 985 | 0 | 0 | 0 |
| Pro | EN light | 251 (191 / 40 / 10 / 10) | 3894 | 0 | 1 / 239 / 11 | 1614 | 0 | 0 | 0 |
| Pro | EN dark | 193 (193 / 0 / 0 / 0) | 2477 | 0 | 0 / 146 / 11 | 991 | 0 | 0 | 0 |
| Control | RU light | 868 (812 / 2 / 0 / 54) | 23960 | 0 | 0 / 3516 / 0 | 9188 | 4605 | 0 | 0 |
| Control | RU dark | 860 (812 / 2 / 0 / 46) | 23955 | 0 | 0 / 3516 / 0 | 9199 | 4606 | 0 | 0 |
| Control | KK light | 715 (667 / 2 / 0 / 46) | 23256 | 0 | 0 / 3607 / 0 | 8688 | 4341 | 0 | 0 |
| Control | KK dark | 715 (667 / 2 / 0 / 46) | 23256 | 20 | 0 / 3607 / 0 | 8688 | 4341 | 0 | 0 |
| Control | EN light | 790 (742 / 2 / 0 / 46) | 23591 | 0 | 0 / 3429 / 2 | 8969 | 4497 | 10 | 10 |
| Control | EN dark | 790 (742 / 2 / 0 / 46) | 23591 | 20 | 0 / 3429 / 2 | 8969 | 4497 | 10 | 10 |

### Findings

No P0 or P1 found by these checks.

| Severity | Finding | Count | Nodes (frame) |
| --- | --- | --- | --- |
| P2 | Promo code error uses the light-theme red on dark, 2.89:1 (screenshot checked) | 2 seen in RU dark | `1692:772596` (`1692:772498`) |
| P2 | Clickable 340x18 text "Nothing found. Click to clear", under the 24 px WCAG minimum | 20 (Control EN, both themes) | `645:562316` (`645:562015`) |
| P3 | Map street labels 2.77:1 | 20 KK dark, 20 EN dark (Control) | `I1692:727498;127:100655` (`1692:727470`), `I1692:727981;127:100655` (`1692:727953`) |
| P3 | Unavailable time slot "10:00" at 2.79 to 3.29:1. Exempt only if it is inactive, and the layer is not marked disabled | most Client fails (about 13 per variant, 28 in RU light) | `I171:306469;127:100448` (`171:306454`), `I1692:845773;127:100448` (`1692:845758`) |
| P3 | Business target 46x48 | 2 in KK light, 2 in KK dark | `I1692:778994;127:102057` (`1692:778895`), `I171:344653;127:102057` (`171:344582`) |
| P3 | Control desktop controls under 48: SidebarItem 240x36, menu option 238x40, top bar search 420x40 and direction 138x40. Above the 24 px minimum | the Control "Under 48" column | `I127:258753;129:889509` (`127:258752`) |

Not itemised: 1 to 4 further Client contrast failures per variant besides the rows above. Re-run the check before
closing Client. Business and Pro had no contrast failures.

### Clipping and overlap on 150%, 200% and size frames

| App | Variant | Text on non-base frames | Fully outside a non-scrolling clip | Cut sideways | Cut vertically | Text over text | Partly under a bottom bar |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Client | RU light | 3388 | 125 | 12 | 0 | 0 | 82 |
| Client | RU dark | 489 | 46 | 2 | 0 | 0 | 23 |
| Client | KK light | 489 | 46 | 2 | 0 | 1 | 23 |
| Client | KK dark | 45 | 45 | 0 | 0 | 0 | 0 |
| Client | EN light | 489 | 46 | 2 | 0 | 0 | 23 |
| Client | EN dark | 45 | 45 | 0 | 0 | 0 | 0 |
| Business | RU light | 3343 | 0 | 4 | 0 | 6 | 132 |
| Business | RU dark | 768 | 0 | 2 | 0 | 6 | 44 |
| Business | KK light | 694 | 0 | 2 | 0 | 2 | 35 |
| Business | KK dark | 0 | 0 | 0 | 0 | 0 | 0 |
| Business | EN light | 432 | 0 | 0 | 0 | 6 | 19 |
| Business | EN dark | 0 | 0 | 0 | 0 | 0 | 0 |
| Pro | RU light | 1918 | 106 | 0 | 0 | 2 | 10 |
| Pro | RU dark | 1918 | 106 | 0 | 0 | 1 | 10 |
| Pro | KK light | 1571 | 56 | 12 | 0 | 2 | 10 |
| Pro | KK dark | 0 | 0 | 0 | 0 | 0 | 0 |
| Pro | EN light | 1573 | 55 | 3 | 0 | 2 | 10 |
| Pro | EN dark | 0 | 0 | 0 | 0 | 0 | 0 |
| Control | RU light | 3946 | 1 | 0 | 3 | 0 | 0 |
| Control | RU dark | 3941 | 1 | 0 | 1 | 0 | 0 |
| Control | KK light | 3941 | 2 | 2 | 3 | 5 | 0 |
| Control | KK dark | 3941 | 2 | 2 | 3 | 5 | 0 |
| Control | EN light | 3941 | 1 | 0 | 3 | 0 | 0 |
| Control | EN dark | 3941 | 1 | 0 | 3 | 0 | 0 |

These are script candidates, not confirmed defects: many are horizontal tables and day strips that are meant to scroll,
or specimen boards. No 150% or 200% frames exist in KK dark or EN dark, and Client and Control have no 150% frames:
**not tested** there. The mid-word check is not reported as a count: most hits were labels with a fixed 48 px height.
One real split: "Материалы" in a SummaryLine at 200% (Pro `127:213467`, frame `127:213411`), P3.

### Scrolling and fixed panels on non-base frames

None of these frames has frame-level vertical scroll; inner scrollers were followed. No content hidden behind a fixed
bottom panel was detected (that check applies only to frames that scroll).

| App | Non-base frames | With content that no scroller reaches | Examples |
| --- | --- | --- | --- |
| Client | 328 | 75 (measured before the dark frames were added) | `127:112478`, `127:112522`, `171:305438` |
| Business | 143 | 4 (day strip runs off the right) | `127:159567`, `171:433398`, `171:435411`, `171:438408` |
| Pro | 260 | 31 | `127:213862`, `127:214425`, `171:401375`, `171:407021` |
| Control | not measured | **not tested** | |

### Content below the frame with no vertical scroll (all frames)

Client 98, Business 30, Pro 0, Control 30. Frames with their own or an inner vertical scroller are not listed. From
Control frame 421 on, only frames whose first three levels overflow were walked. Business `127:141826` now scrolls
inside `body` and is not listed.

- Client: `127:103397`, `127:105079`, `127:105161`, `171:305438`, `171:305452`, `171:305466`, `171:305480`, `171:305494`, `171:305508`, `171:305522`, `171:305536`, `171:305550`, `171:305564`, `171:305847`, `171:305865`, `171:305880`, `171:367649`, `171:307794`, `171:307808`, `171:307822`, `171:307836`, `171:307850`, `171:307864`, `171:307878`, `171:307892`, `171:307906`, `171:307920`, `171:308203`, `171:308221`, `171:308236`, `171:368601`, `171:310220`, `171:310234`, `171:310248`, `171:310262`, `171:310276`, `171:310290`, `171:310304`, `171:310318`, `171:310332`, `171:310346`, `171:310662`, `171:310680`, `171:310695`, `171:369553`, `171:312680`, `171:312694`, `171:312708`, `171:312722`, `171:312736`, `171:312750`, `171:312764`, `171:312778`, `171:312792`, `171:312806`, `171:313122`, `171:313140`, `171:313155`, `171:370505`, `992:204863`, `992:206720`, `992:208585`, `992:210432`, `992:212270`, `992:214087`, `992:215904`, `992:217746`, `992:219602`, `992:221474`, `992:223337`, `1692:860195`, `1692:860197`, `1692:860199`, `1692:860201`, `1692:860203`, `1692:860205`, `1692:860207`, `1692:860209`, `1692:860211`, `1692:860213`, `1692:860278`, `1692:860280`, `1692:860282`, `1692:861221`, `1692:898006`, `1692:898008`, `1692:898010`, `1692:898012`, `1692:898014`, `1692:898016`, `1692:898018`, `1692:898020`, `1692:898022`, `1692:898024`, `1692:898089`, `1692:898091`, `1692:898093`, `1692:899032`
- Business: `127:142030`, `127:142228`, `127:143466`, `127:143644`, `127:143751`, `127:146665`, `127:146863`, `127:148101`, `127:148279`, `127:148386`, `127:151115`, `127:151313`, `127:152551`, `127:152729`, `127:152836`, `127:155565`, `127:155763`, `127:157001`, `127:157179`, `127:157286`, `1692:780308`, `1692:780535`, `1692:785997`, `1692:786175`, `1692:786282`, `1692:813504`, `1692:813731`, `1692:820760`, `1692:820938`, `1692:821045`
- Control (28 to 72 px; a desktop browser would scroll these, the prototype does not): `127:248411`, `127:248576`, `127:258072`, `127:258237`, `127:267733`, `127:267898`, `127:277394`, `127:277559`, `365:231833`, `365:232285`, `1238:348245`, `1238:349716`, `1238:351187`, `1238:352658`, `1486:561352`, `1486:561517`, `1486:571029`, `1486:571194`, `1692:727470`, `1692:727953`, `1834:748733`, `1834:748847`, `1937:804172`, `1937:804286`, `1937:807436`, `1937:807550`, `1937:835048`, `1937:835162`, `1937:838312`, `1937:838426`

## Rules

- Touch targets at least 48x48 dp; primary action 56. Control pointer controls are 36 to 40 px (above the 24 px minimum
  of WCAG 2.5.8, below 44). `NoticeLine` is 44 high: give it 48 if it becomes tappable.
  The `AppBar` chip is 32 high: give it a 48 px hit area if it is tappable.
- Status is icon plus words. Selection, urgency and errors never rely on colour alone.
- Text scales to 200%: rows and cards grow, buttons wrap to two lines, nothing is truncated on prices, times or actions.
- Reduced motion: movement becomes a 120 ms fade.

## Screen reader semantics (VoiceOver / TalkBack), design specification

| Component | Role, name, value | Behaviour |
| --- | --- | --- |
| Button | button; label | Disabled and loading announced; loading keeps the label and says "busy" |
| IconButton | button; action name, never the icon name | Badge count part of the name |
| Chip, FilterChip | button or checkbox; label, "selected" | Count read after the label |
| Input, Search | text field; visible label, value | Helper and error linked to the field; errors announced when they appear |
| OTP | one text field "Code, 6 digits" | Not six separate fields; paste and SMS autofill |
| Toggle, Checkbox, Radio | switch / checkbox / radio; label, state | Whole row is the target |
| Segmented, Tabs, NavBar | tab; label, "selected", position n of N | Badge in the name |
| AppBar, SectionHeader | heading; back button named "Back" | Section action is a separate button |
| ListRow, Order/Request/Job cards | group read as one sentence; card opens details | Card actions are separate buttons in visual order |
| StatusTag | static text "Status: ..." | Icon hidden |
| Rating | "4.9 of 5, 120 reviews"; input: adjustable 1 to 5 | Stars hidden individually |
| StageBar, TimelineItem | "Stage 3 of 5: ..." | State (done, current, next) spoken |
| SlideAction | button; action label | Activation by double tap (no drag required) then confirm; haptic on completion |
| DayChip, TimeSlot, CalendarCell | button; full date or time, "selected", "busy" | Disabled announced |
| DayEvent, LaneHeader, NowLine | time, title, status; lane name and count | NowLine hidden |
| TableCell | cell with column header | Sortable headers announce order (sorting is not in the API today) |
| Dialog, sheet, SidePanel | dialog with title | Focus moves inside, is trapped, returns to the opener; close is a named button |
| Menu, MenuItem | menu button with expanded state; menu items, "selected" | Esc closes and returns focus |
| Collapsed sidebar | button; section name, "current page"; tooltip | Tooltip on focus and hover |
| Snackbar, Banner | live region (polite; errors assertive) | Action reachable; snackbar does not vanish while focused |
| State/* | heading plus body, one retry button | Illustration hidden |
| Loading skeleton | one "Loading" announcement | Blocks hidden |
| Avatar, photos, Map | decorative, or a short name if informative | Address is always available as text |
| Logo | "ZANGAR", "ZANGAR Pro" and so on | Mark alone is labelled once |

## Control keyboard and focus, design specification

- Tab order: skip link, sidebar, top bar (search, direction, notifications, profile), page actions, filters, table, side panel.
- Visible focus on every control: `State=Focused` on Button, Chip, FilterChip, SidebarItem, QueueItem and MenuItem;
  `V3.1/FocusRing` (2 px, 2 px offset) elsewhere. Only for
  keyboard traversal.
- Sidebar: Tab enters, Up/Down move, Enter opens. Table and queue: Up/Down rows, Enter opens, Space selects, Tab goes to
  row actions. Ctrl K focuses search. Esc closes the top dialog, menu or panel and returns focus.
- Segmented, tabs, menus, date picker: arrow keys inside, Tab leaves.
- Destructive dialogs open with focus on the safe button. No shortcut performs a destructive action directly.

## Not verified

VoiceOver and TalkBack on devices, keyboard behaviour in a running Control app, 200% text in KK dark and EN dark,
colour-blindness simulation, motion. These are **not passed**: they need the
implemented apps (design prototypes cannot run screen readers).
