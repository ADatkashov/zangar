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

## Screens, measured (four V3.1 app pages, 2026-12-30, after the component changes)

Method: script over every visible text layer and every node with a click or press reaction. Contrast compares the text
colour with the solid layers behind it (ancestors and earlier siblings); threshold 4.5:1, or 3:1 for 24 px and for 19 px
bold. Text over images or gradients and disabled text are excluded. Targets: under 48x48 on frames narrower than 768,
under 36 px on wider ones; a child of a clickable parent is not counted. Pro and Control may still have been changing.

| Page | Text layers | Contrast failures | Not measured (image) / disabled | Click targets | Too small |
| --- | --- | --- | --- | --- | --- |
| Client `127:102716` | 11,015 | 0 | 96 / 63 | 5,156 | 0 |
| Business `127:140442` | 21,508 | **8** | 0 / 8 | 5,023 | 0 |
| Pro `127:202323` | 13,257 | 0 | 0 / 12 | 4,939 | 0 |
| Control `127:245566` | 68,808 | **54** | 0 / 0 | 20,103 | **66** |

### Business: 8 contrast failures (read-only shown as 60% opacity)

| Ratio | Count | Example text nodes (frame) |
| --- | --- | --- |
| 2.71, light | 6 | `171:410864`, `I171:410873;127:100292` (`171:410845`); `171:420151` (`171:420132`) |
| 3.68, dark | 2 | `171:416513`, `I171:416522;127:100292` (`171:416494`) |

Fix: full opacity and the read-only treatment in `design-system.md`.

### Control: 54 contrast failures (table rows that render black)

12 row frames bound to `color/surface` have a stored black paint, so they render black although the variable resolves to
white (confirmed by screenshot of `171:385930`). Ink text on them is 1.12:1 (36 layers), muted text 3.12:1 (18).
Rows: `171:385972`, `171:386224`, `171:386231`, `171:388388`, `171:388640`, `171:388647`, `171:390804`, `171:391056`,
`171:391063`, `171:393220`, `171:393472`, `171:393479`. Fix: bind the fill again. These are screen layers, not
components; the Control owner has to do it.

### Control: 66 small targets

| Node | Count | Size | Example nodes (frame) | Fix |
| --- | --- | --- | --- | --- |
| `SidebarItem` on frames narrower than 768 | 40 | 232x36 | `127:253947`, `127:253950` (`127:253928`); `127:282930` (`127:282911`) | 48 px rows on touch |
| local `SummaryLine · link` | 18 | 268x33 | `171:428707`, `171:428711` (`127:255358`); `171:428759` (`127:274680`) | swap to `SummaryLine Type=Link` |
| clickable `SummaryLine` | 8 | 328x33 | `127:255972` (`127:255871`); `127:275294` (`127:275193`) | swap to `Type=Link` |

Limits: controls drawn without a reaction are not counted as targets; spacing exceptions of WCAG 2.5.8 were not applied;
opacity and overlap are approximated from layer order. The earlier orange-text scan below still holds.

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

VoiceOver and TalkBack on devices, keyboard behaviour in a running Control app, 200% text and long KK/EN strings on
screens, small phones and tablets, colour-blindness simulation, motion. These are **not passed**: they need the
implemented apps (design prototypes cannot run screen readers).
