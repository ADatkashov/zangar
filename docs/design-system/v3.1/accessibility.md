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

### Content below the frame with no vertical scroll (re-scan, 2026-12-31)

Replaces the 2026-12-30 lists (Client 98, Business 30, Control 30). Every visible screen frame was walked again
(Client 3944, Business 2205, Pro 1575, Control 4892 at the time of the pass).

- Client 0, Business 0, Control 0.
- Pro 6, 8 px each, price "add line" sheet (`sheet` layer extends below the frame), P3: `127:203071`, `127:205376`, `127:207681`, `127:209985`, `1692:692389`, `1692:705330`.

### Prototype destinations (overlay and navigation), 2026-12-31

A destination is flagged if it clips visible content in a direction it cannot scroll, is narrower than 120 or lower
than 60, has no visible child, or does not exist. Client, Business and Pro: every NODE navigation and overlay action
on visible layers was followed. Control: every screen frame was evaluated instead, which includes every possible
destination; only its first 308 frames were also followed action by action.

- No 100x100 or otherwise tiny, empty or missing destination found on any page.
- Client, Business: no clipped destination. Pro: only the six sheets above.

### Other clipping found by the same pass (all four sides)

- **P2** Client 200% home, app bar actions (bell) run 40 px past the right edge: `992:206936` (ru),
  `992:219818` (kk). Scripted, not viewed.
- **P2** Business tablet 834: `settings-shortcut` sits 304 px past the right edge: `171:431148`. Scripted, not viewed.
- **P2** Control "Today" 1024/1280, KK and EN, light and dark: the title wraps to three lines and its first line is
  cut at the top (screenshot checked on `1937:801822`, KK 1280). 8 frames: `1937:801822`, `1937:802299`, `1937:805086`, `1937:805563`, `1937:832698`, `1937:833175`, `1937:835962`, `1937:836439`.
- **P3** Control 200% frames at 1440: the top bar content is 11 px taller than the bar (screenshot of
  `1937:850134`: title readable, search field top edge cut). 101 frames.

Control frames with content above the top edge (109; the full Control pass a few minutes earlier counted 118 while
the page was being edited): `1937:801822`, `1937:802299`, `1937:805086`, `1937:805563`, `1937:832698`, `1937:833175`, `1937:835962`, `1937:836439`, `1937:850134`, `2041:876144`, `2041:876328`, `2041:876704`, `2041:877024`, `2041:877341`, `2041:877686`, `2041:878024`, `2041:878208`, `2041:878584`, `2041:878904`, `2041:879221`, `3690:806902`, `3690:807209`, `3690:807405`, `3690:807760`, `3690:808130`, `3690:808377`, `3690:808633`, `3690:808873`, `3690:809181`, `3690:809533`, `3690:809828`, `3690:810099`, `3690:810436`, `2041:879566`, `2041:879904`, `2041:880088`, `2041:880464`, `2041:880784`, `2041:881101`, `3690:813732`, `3690:814039`, `3690:814235`, `3690:814590`, `3690:814960`, `3690:815207`, `3690:815463`, `3690:815703`, `3690:816011`, `3690:816363`, `3690:816658`, `3690:816929`, `3690:817266`, `2041:881446`, `2041:881784`, `2041:881968`, `2041:882344`, `2041:882664`, `2041:882981`, `3690:817617`, `3690:817924`, `3690:818120`, `3690:818475`, `3690:818845`, `3690:819092`, `3690:819348`, `3690:819588`, `3690:819896`, `3690:820248`, `3690:820543`, `3690:820814`, `3690:821151`, `2041:883326`, `2041:883664`, `2041:883848`, `2041:884224`, `2041:884544`, `2041:884861`, `3690:823547`, `3690:823854`, `3690:824050`, `3690:824405`, `3690:824775`, `3690:825022`, `3690:825278`, `3690:825518`, `3690:825826`, `3690:826178`, `3690:826473`, `3690:826744`, `3690:827081`, `2041:885206`, `2041:885544`, `2041:885728`, `2041:886104`, `2041:886424`, `2041:886741`, `3690:827432`, `3690:827739`, `3690:827935`, `3690:828290`, `3690:828660`, `3690:828907`, `3690:829163`, `3690:829403`, `3690:829711`, `3690:830063`, `3690:830358`, `3690:830629`, `3690:830966`.

Limits: descendants are followed three or four levels and not past a clipping layer, so content cut inside an inner
clipping container is not detected. Figma Presentation was not used.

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
