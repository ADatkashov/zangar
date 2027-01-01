# Design V3.1: Control stream

Agent identifier: `ZANGAR-FIGMA-CONTROL` (role: Control page of the Design V3.1 Figma file). Use it in every report and record; restore it on resume.

Figma file `7kPoFF8gwuCOJSOe2rkZzU`, page "V3.1 — Control" (`127:245566`) only. No V3 pages, other V3.1 pages, shared components or variables were edited. No Flutter, backend or business-logic changes, no commits, no paid resources.

"Sections" below are listed in the order RU light, RU dark, KK, EN.

## Defects fixed

### P0

| Defect | Fix | Where |
|---|---|---|
| Direct Payment Mode: the refund button and dialog read as a platform bank operation | "Request a return from the business" / "Send request" plus a note that no money moves | frames 59, 21r, 56 and equivalents |
| Direct Payment Mode: the "return done" state changed the payment as if money had moved | Frame 21s now shows the payment unchanged, with a "request sent to the business" toast | 21s (new content nodes `167:267051`, `167:267137`, `167:267223`, `167:267309`) |
| Direct Payment Mode: an online "payment refunds" table was shown | Table hidden and replaced by a note; KPI changed from 3 to 2 returns (9 500 to 8 000 ₸) | 91, 110 |
| Wording "double charge" / "I was charged" implied a platform debit | Changed to "paid twice" wording in RU, KK, EN | dispute and support frames, 21r |
| Dispute refund field did not say that no money moves | Field is "return to client"; confirmation states that no money moves | 04, 03p |
| 12 table rows rendered black (surface binding without a resolved colour; reported by the Design System measurement, 54 contrast failures) | Fill rebound with the resolved surface colour | `171:385972`, `171:386224`, `171:386231`, `171:388388`, `171:388640`, `171:388647`, `171:390804`, `171:391056`, `171:391063`, `171:393220`, `171:393472`, `171:393479` |

### P1

| Defect | Fix | Where |
|---|---|---|
| Brand name used as the screen title | Main area shows the section name; brand stays in the sidebar and on sign-in | Today, search, menu and adaptive frames |
| "Завершён" / "Аяқталды" for a completed order | "Выполнен" / "Орындалды" / "Completed" | 31 RU text nodes, 20 KK |
| Commission shown in bps | Percent with up to two decimals | 145, 146 and dialogs |
| Dead table rows | Row opens a detail panel overlay: 202 panels, 224 rows per language; 1 row per language skipped (table has no header) | sections `167:277339`, `171:300450`, `171:325304`, `171:338650` |
| Filter chips did nothing | Dropdown menus: 143 + 8 chips per language, about 92 menus | sections `171:360285`, `171:361666`, `171:363047`, `171:364441` |
| Orders: status tabs, pagination and sorting did nothing | Filtered views (in progress, scheduled, completed), page 2 with back link, sort menu ("oldest first" marked as needing API support) | sections `171:385929`, `171:388345`, `171:390761`, `171:393177` |
| Irreversible actions without confirmation (approve company, approve or reject specialist, withdraw or close a return, end sessions, false positive) | Confirmation dialogs: 10 per language; CSV export buttons open an export dialog (5 per language) | sections `171:423302`, `171:442122`, `171:432235`, `171:432975` |
| Queue items did nothing | 33 items per language open a detail panel | sections `171:442278`, `171:442504`, `171:442730`, `171:442956` |
| Roles and permissions not visible | Matrix taken from `OperatorRole.java` / `OperatorPermission.java`, linked from a new tab on screen 23; first six permissions are super_admin only | frames `365:228288`, `365:228952`, `365:229614`, `365:230276` (section `365:232807`) |
| 150 % desktop text truncated money amounts and sidebar labels on every section | Truncation turned off; rows, cells, buttons, chip and KPI rows grow or wrap; money columns widened; sidebar labels wrap | all language sections and `CT/Sidebar` `129:889506` |
| Filter menus closed without showing a result | 80 filtered-result frames and 40 menus per language for 03, 06-12, 21, 23, 24, 153; the chip shows the value and clears it; empty state where nothing matches; "needs backend" note where the list API has no parameter (08 and 09 city, company, status; 12 status) | sections `645:437212`, `645:505487`, `645:530274`, `645:559477` |
| Dead controls (actions, period chips, tabs, icon buttons) | Per language: 20 navigate, 23 ask for confirmation, 30 say "the API has this operation, the form is not drawn", 70-72 say "this view is not drawn", 2 first-page arrows look disabled, 2-4 language chips switch section. A script found no unwired Button, Chip, FilterChip or IconButton left in RU light and KK | sections `670:664452`, `670:664957`, `670:665340`, `670:665723` |
| Click targets too small | Sidebar items 48 px on frames narrower than 1280; clickable summary lines use `SummaryLine` `Type=Link` (48 px) | RU light, dark, KK, EN, adaptive |
| Refund field clipped in the fixed-height dispute panel after a component change | Panel item spacing reduced; a script over 44 dispute panels found none overflowing | `127:245803`, `127:255464`, `127:265125`, `645:437213`, `645:437534`, `645:505488`, `645:505809`, `645:530275`, `645:530596`, `645:531542` and 4 more |

### P2 found in the Presentation run (all four variants)

| Finding | Fix | Where |
|---|---|---|
| Empty "Resolved" support queue still showed "take" panel | Centre and side columns hidden, "no record selected" shown; same for every empty or re-filtered queue | filtered-result sections, e.g. `645:439750` |
| Approve or reject company / specialist did not update the queue | Item removed from queue, chip counter and sidebar badge lowered, decision step marked with the result, empty-queue text | 08s, 08r, 09s, 09r |
| Cancelled order still showed "accepted by specialist" as current step | "Cancelled" is the current step, later steps done or hidden | 50c |
| Orders "City" left the table unchanged | Almaty and Astana results; city comes from the company of each row | `924:429010` to `924:432076` |
| "Reject claim" had no result | Each of 03, 04, 05 has its own confirmation and result (status, queue, badge, toast, review step) | sections `815:527798`, `815:528757`, `815:529584`, `815:530411` |
| Most phone list rows were dead or opened another record | Each row opens its own record (87 record frames from the row's facts, or the existing full record for order 1071); "More" menu rows wired; search result 1062 no longer opens 1071 | sections `924:432794`, `924:434277`, `924:435400`, `924:436474` |

### Click recheck of round 3 (all four variants)

| Finding | Fix | Where |
|---|---|---|
| P2: tabs of the cancelled order led to the active order ("Problem", reschedule and cancel buttons, old progress) | Cancelled variant of each of the six tabs: cancelled tag, no reschedule or cancel buttons, "Cancelled" as the current status; chips linked among these variants | sections `1238:347960`, `1238:349431`, `1238:350902`, `1238:352373` |
| P2: phone dispute row 1063 opened dispute 1042 | 1063 opens its own record, 1042 opens the full decision screen; specialist Нурлан Б. no longer opens another specialist; dead rows on the RU adaptive phone specimens wired. A script matched the destination of every phone list row to the row | phone lists, record sections |
| P2: 200 % table headers broke mid-word and a badge overlapped "1 дн 4 ч" | Columns widened to the longest word and to badge width; a script over all 68 reflow frames found no word wider than its box and no overlapping cells | sections `924:437730`, `924:448854`, `924:504148`, `924:512981` |
| P3: rejected specialist kept an empty reason field | Field replaced with "the reason is saved with the application" | 09r |
| Collapsed sidebar background ended mid-page | Sidebar fills the frame height | 1024 and 200 % layouts |

### Second click recheck: cancelled order

| Finding | Fix | Where |
|---|---|---|
| "Add note" opened the active problem queue | Opens a cancelled Communications state with the note toast | `1321:353065`, `1321:353771`, `1321:354477`, `1321:355194` |
| "Request a return" opened the dialog over the active order and led back to active Payment | Own dialog over the cancelled order; close returns to cancelled Payment, send opens a cancelled "request sent" state | dialogs `1321:353301`, `1321:354007`, `1321:354713`, `1321:355430`; results `1321:353507`, `1321:354213`, `1321:354919`, `1321:355636` |
| EN cancelled Statuses still showed "Accepted by specialist" as current | "Cancelled" is the current step | `1238:353354` |

A script walked every path from 50c in the four variants (82 per variant, excluding sidebar and top bar): none leaves the cancelled-order frames. Not re-run in Presentation.

### Open items closed

| Item | Fix | Where |
|---|---|---|
| Desktop 200 % had no reflow layout | 17 main screens per language: collapsed sidebar, one column, panels below the list, text doubled | sections `924:437730`, `924:448854`, `924:504148`, `924:512981` |
| Orders first column collapsed at 1024 | 1024 layout with collapsed sidebar and the panel below the table, for dark, KK, EN (RU light already had one) | section `924:523698` |
| Filtered views had no counters | "Shown: N" on filtered views; support SLA line recalculated; cards on clients and finance labelled as unfiltered totals | filtered-result sections |

### P2

- Compact table mode (`11c`) and collapsed sidebar (`11r`) as optional toggles on Orders.
- Dispute panels link to company and orders; order panel links to client and company (8 links per language).
- "super_admin only" caption on company and specialist moderation screens (8 per language).
- Order and other tab chips wired where the target frame exists (7 per language).
- 150 % text specimen for Orders `365:231833`: collapsed sidebar, no side panel, wider columns, taller rows.
- Keyboard order and focus specimen `365:232285` (RU light).

## Flow starting points

34, all resolving. The 32 that existed are unchanged: per language sign-in (desktop, phone), dispute decision, Beauty phone, no access, loading and error, growth, commission online example. RU light roots: `127:245569`, `127:245586`, `127:245697`, `127:252188`, `127:247663`, `127:247682`, `127:253697`, `127:253018`. Added: `127:246210` (orders: filters, pages, compact) and `365:228288` (roles).

## Checks that were run

- Script, round 1, per language section: no broken prototype destinations (3 732 links in RU light, 3 756 in dark, KK, EN), no text under 12 px, no "bps" or "Завершён". In KK "аяқталды" remains once in an integrity-check message, which is correct there.
- Round 2, RU light re-run: 3 877 links, none broken, no text under 12 px, no black rows. It found one "Завершено" on frame 145, then replaced in RU light and dark. Dark, KK and EN were not re-run after the dead-control wiring.
- Round 2, filtered-result sections: no broken destinations (2 593 links each), no text under 12 px, no "bps" or "Завершён", no black rows, no overlapping frames. Notice sections: same text checks clean (their buttons only close).
- 150 % text simulation on 17 main screens (temporary clones, removed): no truncation and no wrapped money in RU light, dark, KK, EN. Left over at run time: one or two long panel labels on 03 or 10 (RU light, KK, EN), made to wrap afterwards and not re-run. KK status tags and header buttons had been fixed before the run.
- KK and EN frames 03, 06, 11, 21, 23, 24 resized to 1920 and 1280: no overflow; at 1024 frame 03 overflows.
- The dedicated RU adaptive frames: no squeezed text.
- Screenshots viewed: orders at 768, 1024, 1280, 1440, 1920 (RU light); orders, finance, today and security at 390 (200 % for orders, today, security); 150 % orders; dark detail panels and collapsed sidebar; KK and EN roles, company moderation, orders and refund dialog. Not every frame was viewed.
- Flow starting points: 34 (copies inherited by new frames were removed).
- Round 3 script, RU light (3 918 links), RU filtered results (2 724), dispute results, phone records, 1024 frames: no broken destinations, no black rows. No overlapping sections, no stray nodes.
- Round 3, 200 % reflow frames: overflow, money-wrap and squeeze checks clean after fixes (finance KPI and status column, "no deadline" on Today in KK and EN). Screenshots viewed for 02/03/06/11/21 samples only.
- The Presentation runs that produced the P2 lists were done by another agent. The fixes made after its click recheck were not re-run in Presentation.
- Round 4: phone row targets checked in RU light, dark, KK, EN and adaptive (the only misses were the adaptive dead rows, wired afterwards); cancelled-tab and record sections have no broken destinations; 34 flow starting points; no overlapping sections.

### Owner-criteria sweep (all four variants)

| Finding | Severity | Fix | Where |
|---|---|---|---|
| Choosing a filter value on screens without drawn results closed the menu silently | P2 | Every non-selected value with no drawn result (222 RU light, 222 RU dark, 224 KK, 224 EN) opens "selection not drawn; the app filters on the server" | menu sections `171:360285`, `171:361666`, `171:363047`, `171:364441` |
| Confirm buttons closed with no result (restrict, publish, hide, reply, return to rework, reschedule, approve and connect, end sessions, false positive, CSV export and others) | P2 | 17 confirm buttons per variant open a result notice naming the action; CSV says no download happens in the prototype. The desktop dispute decision confirmation now opens the drawn "decided, next" frame 05 | result sections `1357:509677`, `1357:510170`, `1357:510663`, `1357:511158` |
| From the cancelled order, Orders and search showed it as "Problem" | P2 | Orders list and search drawn with 1071 "Cancelled" (panel without reschedule and cancel, tabs lead to cancelled tabs); links on the cancelled frames retargeted | `1359:524700`, `1359:525338`, `1359:525976`, `1359:526614` (orders); `1359:524814`, `1359:525452`, `1359:526090`, `1359:526728` (search) |

## Frames changed in this sweep

- New: sections `1357:509677`, `1357:510170`, `1357:510663`, `1357:511158` (18 overlays each) and the eight orders and search frames above.
- Rewired: option rows in the four menu sections; confirm buttons in sections `670:664452`, `670:664957`, `670:665340`, `670:665723`, `171:423302`, `171:442122`, `171:432235`, `171:432975`; frames in `1238:347960`, `1238:349431`, `1238:350902`, `1238:352373` and 50c (`127:254477`, `127:264138`, `127:273799`, `127:283460`).
- Moved: the four cancelled-order sections (spacing only).

## Open list (current)

No P0, P1 or P2 is known open. This is not a full proof: the latest changes have not been clicked through in Presentation. Everything below is P3 or an intentional prototype limit.

| Item | Grade | Reason it stays |
|---|---|---|
| Filter results drawn only for 03, 06-12, 21, 23, 24, 153 (and Orders "City"); other values show the "not drawn" notice | Limit | Static frames; one frame per value per screen per variant would add several hundred frames |
| Filters are not combined; tab and KPI totals are not recalculated | Limit | Combinations grow exponentially; needs live data |
| Confirm results are a notice; the underlying screen is redrawn only for dispute reject, company and specialist decisions, and order cancel | Limit | Prototype has no shared data state |
| After approve, reject or cancel, Today counters, sidebar badges and other queues keep old values. For order 1071 the Today row, problem queue, "Problem 4" tab and badge are old; going to another section and back to Orders shows the earlier state | P3 limit | Would need a copy of the whole navigation graph per action; verify live updates in Flutter |
| Forms for API operations are not drawn (notice says so) | Limit | No agreed form design; the control is not silent |
| Phone records have no actions or history | P3 limit | Phone is a lookup surface in this prototype; desktop carries the actions |
| 200 % drawn for 43 frames per variant (17 reflow screens separately); other frames covered by block type only (table below), not drawn | P3, NOT DRAWN | Figma has no text-scale setting, each state is hand-built; verify with `textScaler` in Flutter |
| At 200 % some short words wrap in narrow cells; dispute photos become wide crops | P3 | Readable, nothing clipped or overlapping |
| 1024 layouts exist for Orders and the RU light adaptive specimens; other screens at 1024 not drawn (frame 03 overflows if simply resized) | P3 limit | Verify responsive layout in Flutter |
| Sorting and pagination only on Orders; oldest-first, inbox counts, bulk actions, saved views, company application and client status filters absent | Limit | Backend does not provide them |
| Sidebar items 36 px on frames 1280 px and wider; some chips in specimen frames under 44 px | P3 | Pointer desktop; above the WCAG 2.2 AA minimum of 24 px |
| Shared `V3.1/Menu` and `V3.1/SidePanelOverlay` not adopted; `SidebarCollapsed` only in 200 % and 1024 layouts | P3 | Visual result matches; swapping 13 000 links risks regressions |
| Flutter still shows "Завершён" (`apps/zangar_control/lib/ui/localization/orders.dart`) and bps (`apps/zangar_control/lib/ui/commercial.dart`) | Out of scope | No Flutter changes before design acceptance |

## Not verified (not counted as passed)

- Presentation-mode run of this sweep, including overlay positions.
- Contrast of the new KK dark and EN dark frames is not measured; screenshots were only checked for KK dark main. Text contrast was measured by script on the RU light and RU dark main sections only (13 139 texts each, none below 4.5:1, or 3:1 from 24 px). KK, EN, overlays, new sections and non-text contrast were not measured.
- Screen-reader semantics (not possible in Figma) and keyboard behaviour (specification drawing only); verify on the Flutter build and real devices.
- A whole-page broken-link check timed out. The 20 menu, notice, result and cancelled sections were checked after this sweep: 2 136 links, none broken.
- Most new frames were viewed on samples only.

## Variant completeness (frame counts by script)

Order: RU light / RU dark / KK light / KK dark / EN light / EN dark.

| Screen or state group | Frames | Gap |
|---|---|---|
| Main screens and states | 197 / 197 / 197 / 199 / 197 / 199 | none; KK and EN dark also hold the roles and 1024 copies |
| Detail panels | 202 in each | none |
| Filter menus | 91 / 91 / 92 / 92 / 92 / 92 | KK and EN have one extra language-specific menu |
| Orders states | 15 in each | none |
| Confirmations and export | 10 in each | none |
| Queue panels | 17 in each | none |
| Filtered results | 122 in each | none |
| Notices | 20 in each | none |
| Result notices | 18 in each | none |
| Dispute rejected | 3 in each | none |
| Cancelled order | 11 in each | none |
| 200 % reflow | 17 in each | none against the 17-screen set |
| Roles and permissions | 1 in each | none |
| Orders at 1024 | 1 in each | none |
| Phone records | 34 / 34 / 33 / 33 / 34 / 34 | KK: one row opens the full order record (below) |
| Adaptive widths 390-1920, 150 %, keyboard | 29 in each | none |
| 200 % dialog, menu, panel and detail-page templates | 13 in each | see the 200 % note below |

Phone record differences:
- 23 records are common to all variants.
- RU and EN have one more: the support ticket row of order Z-100042 opens its own record. In KK the same row opens the full order record `127:271343`, so no scenario is missing.
- The 10 adaptive-only records (four payments, six queue summaries) now exist in all six variants.

## 200 % templates (sections "V3.1 · 200 % · диалоги и детали · …", x = 240000)

43 frames per variant in the six variants: 13 dialog, menu, panel and detail templates, 14 layout representatives, 01 and 01m (27 earlier and new frames in each section), plus the 17 reflow screens. Scripted checks: no word broken mid-word, no text above the top edge. Viewed as screenshots: a few frames only (RU light dialog page and phone list, KK dark dialog page); the rest were not viewed. System status bar and bottom navigation labels stay at base size (as in the 390 px adaptive frames). No Presentation run.

**Not drawn individually:** the other main frames (RU light numbering; other variants have the same structure). Each is covered by block type: a script matched its layout blocks (rows, table, side panel, queue columns, overlays, phone list) to drawn frames. This is a structural argument, not a visual check of that frame; generic "box" blocks (forms 69, 87-90, 99, 101, 144) are the weakest match. Verify them in Flutter with `textScaler`.

| Drawn frames that cover | Frames not drawn |
|---|---|
| 11 | 15, 19 |
| 14 | 17, 18, 35 |
| 21 | 37 |
| 24 | 25, 26, 27, 44 |
| 50 | 51, 52, 54, 56, 108 |
| 67 | 39, 40, 41, 60, 62, 63, 66, 70, 72 |
| 78 | 94 |
| 91 | 45, 75, 76, 92, 106, 107, 150, 152, 163 |
| 149 | 84, 145, 146, 148, 154, 156, 157, 158 |
| 151 | 162, 164 |
| 153 | 155 |
| 03q | 02m, 03m, 03n, 11m, 119m, 120m, 121m, 122m, 123m, 124m, 125m, 126m, 127m, 128m, 129m, 130m, 131m, 132m, menu, search, 03p, 120s, 121s, 123s, 124c, 124x, 124r, 124y |
| 04+07+11 | 13 |
| 02+03 | 22, 32, 36, 71, 133 |
| 02+14 | 28 |
| 04 | 29 |
| 03+21 | 31, 33 |
| 02+21 | 34 |
| 02+04 | 38, 134, 135, 136 |
| 04+46 | 47 |
| 02+07 | 48 |
| 21+50 | 53, 55 |
| 21+67 | 61 |
| 04+67 | 64, 68, 73 |
| 02 | 69, 87, 88, 89, 90, 99, 101, 144 |
| 02+91 | 74 |
| 149+20 | 77, 82, 83, 93, 109 |
| 14+21+50 | 79 |
| 14+50 | 80 |
| 03+91 | 81 |
| 14+57 | 85, 137, 138, 139 |
| 04+91 | 86, 110 |
| 14+67 | 95, 96, 97 |
| 12+91 | 100 |
| 02+24 | 102, 103, 104, 105 |
| 04+24 | 111, 112, 141 |
| 04+14 | 113, 114, 115, 118 |
| 57+98 | 116 |
| 04+07 | 117, 08d |
| 14+21+57 | 140 |
| 04+11 | 142, 143 |
| 03+78 | 159 |
| 03+161+91 | 160 |
| 05+06 | 06s, 06a |
| 05+07 | 08s, 08r, 09s, 09r, 10s, 07s |
| 05+50 | 50c, 50r |
| 04+21 | 21r |
| 05+21 | 21s |
| 05+153 | 153a, 153s |
| 04+153 | 153d |
| 05+24 | 25s |

## Phone records: detail

Server-data notes are replaced by labelled fields in all six variants. Values come from the matching desktop panel (client, visit, status, amount, company, payment fields, resolution, salon, service) or from the record's own list line. No value was invented and no action was added. Limits: support tickets, specialist applications and queue summaries have only the list-row fields, and Generic "Details" labels were replaced with field names from `services/home-services/api/openapi.yaml` (support queue: category, priority, status; specialist request: partner, city, status; business application: status; queue: total, oldest, overdue). The support queue API has no client name, so client names were removed from ticket rows and messages (2026-12-31). Ticket message history, specialist documents and application documents are not drawn.

## Re-check of documented limitations

- 200 % on dialogs, menus, panels and main detail pages: templates drawn (above); the remaining pages are NOT DRAWN.
- KK and EN adaptive widths: was a gap, built.
- Phone records with a "comes from the server" note: was a real gap, fixed.
- Missing KK dark and EN dark: was a real gap, fixed.
- Order number, address, client name, salon, booking numbers, order total: were real defects (X-1, X-2, X-5, X-10, X-14), fixed.
- The other rows of the open list stay as prototype limits or P3 as graded.

## Changed frames (this round)

- Sample data: every frame that showed the old values, about 3 250 text nodes in all then-existing sections.
- New dark sections: all sections named "… · тёмная" from `1486:558500` (x + 100000) and `1834:745906` (RU adaptive dark); ten dark records added to `924:434277`.
- Records detailed: sections `924:432794`, `924:434277`, `924:435400`, `924:436474` and the KK and EN dark record sections.
- Four RU dark links that opened light frames now open dark frames.
- Checks: 19 small dark sections have 2 785 links, none broken and none leaving dark. No remap left an unmapped light target. A link check of the large dark sections timed out. No sections overlap (checked last; `924:434277` moved down).

## Final gaps round: checks

- Link check over all 4 807 frames on the page, in batches: 52 315 links, none broken, none leading from a dark frame to a light one or from light to dark.
- A second sample-data sweep fixed values the first one missed: text held in component properties, the Kazakh and English address forms, and 9 500 ₸ on the main order's own screens.
- Not done: Presentation run of the new frames, contrast on KK and EN dark frames, visual review of most KK and EN adaptive frames (only an overview screenshot of KK and untranslated-text scripts). The KK orders title break seen there was fixed on 2026-12-31.

## Component requests (for the Design System owner)

Requests 1, 3, 5 and the `SummaryLine` link were since delivered (see `design-system.md`); only the link variant is used here. Still open: 2, 4, 7 and the binding fix in 6.

1. `CT/Sidebar`: a collapsed (72 px) variant with tooltips and a collapse control, and a layout that does not truncate labels at 150 % text.
2. Data table and row: column min-widths that grow with text scale (money must never truncate), a compact density (40 px) and a focus state.
3. Side detail panel (420 px) with scrim, and a dropdown menu component with selected and focus states; both were built locally from frames and variables.
4. Confirmation dialog component; `V3/Button` in a horizontal dialog row needs hug sizing by default (it overflowed).
5. Visible focus variants for Button, Chip, FilterChip, SidebarItem, QueueItem.
6. `V3/SummaryLine` `Type=Link` (main `471:247390`): its two text layers are not bound to `Label` and `Value`, so switching to it shows the default "Работа / 8 000 ₸". The texts were overridden by hand on this page; bind them in the component.
7. `V3/Control/TopBar`: a subtitle slot (title truncation is on by default).

## Resume log (Control stream)

Order of work: A. sample-data alignment (X-1..X-15), B. KK Dark / EN Dark and other variant gaps, C. mobile card section differences, D. server-note cards drawn in detail, E. re-check of limitations, completeness table.

- A started. Not yet changed anything in Figma. RU light inventory done (`127:245568`): order numbers №1071, 1070-1031 (27 distinct, plus №0998, №0951, №1012), "ул. Абая, 42" (not 44 / пр. Абая, those are other places), "Алия К.", "Салон «Лаванда»" with B-0412/0411/0408/0399/0395/0390.
- A done (all 55 sections, all variants): order numbers to `№Z-100042` / `№Z-10NNNN`, address "Абая, 24", "Алия Н.", "Студия Lumi", salon records `BK-100214..100219`, "Комиссия 0%", main order total 9 500 ₸ (estimate 8 000 + 1 500, materials 0), client booking = women's haircut, 30 Dec 13:30, 7 000 ₸. About 3 250 text nodes. Changed frames: every frame that showed these values; main ones 11, 50 family, 57, 58, 42, 43, 131m, their filtered, dialog, phone, 200 % and cancelled copies. Frame names still say "№1071".
- Next: B (six variants), C (phone card sections), D (server-note cards), E (limitations).
- B, C, D, E done (see the sections above). (KK and EN adaptive built later, see below.) Remaining: contrast and Presentation run.
- B in progress: KK and EN sections cloned to Work Dark (mode `70:3`), new sections named "… · тёмная" from `1486:558500` (x = source x + 100000), 1 499 frames. Source-to-clone map and remap progress are in Figma shared plugin data `zangarctl` keys `dk`, `rm`, `rmcode` (run `return await new Function(figma.root.getSharedPluginData('zangarctl','rmcode'))();` until done = of).

## Resume log, final gaps round

- Block 1 done: KK and EN adaptive specimens (light): sections `127:284212` copies named "… · KK" and "… · EN" at x 200000 / 215000, plus 10 records each in `924:435400` and `924:436474`. Map in shared plugin data `zangarctl` key `ad`, dictionary key `dict`.
- Found and fixed: the earlier sample-data pass missed values held in component text properties (about 1 250 instances, including "Алия К.", "Абая, 42", old order numbers, 8 000 ₸). Sweep script in key `prop`, position in key `pi`.
- Block 2 done: KK and EN dark adaptive sections and records, links remapped, no overlaps. Next: block 3 field labels, block 4 200 %, block 5 link check.
- Block 3 done: 186 generic 'Details' labels replaced by field names (support queue: category, priority, status; specialist request: partner, city, status; business application: status; queue: total, oldest, overdue). The support queue API has no client name; the ticket rows' name line is kept as in the list and recorded as absent from the contract.
- Block 4 (200 % templates, shared plugin keys `z2`, `z2ids`, `z2map`) and block 5 (link check, keys `lc`, `lcrun`) done.

## Round of 2026-12-31 (coordinator and accessibility.md items)

- KK 390 px at 200 %: title "Тапсырыстар" did not fit (404 px in 362). Now broken at the morpheme boundary "Тапсырыс-/тар" (`1937:803686`, dark `1937:834562`). Flutter needs the same rule or a wrap check.
- Ticket rows and ticket messages: client names removed (the support queue contract has no client name). Rows show the status only, messages "Клиент · 14:20" / "Client · 14:20"; 76 texts, 18 record labels, all variants. "Низкий · Тимур Б." stays: it is the assignee (`assigneeName`).
- 150 % orders frames: table area now scrolls (`365:231848`, `1834:748748`, `1937:804187`, `1937:807451`, `1937:835063`, `1937:838327`); 6 more frames got vertical scroll (`365:232285`, `1834:748847`, `1937:804286`, `1937:807550`, `1937:835162`, `1937:838426`). The other frames listed in accessibility.md as "content below the frame" hold no text or control below the frame: the overflow is the clipped map placeholder. No frame has content cut on the right without a horizontal scroller (script, non-base frames).
- Targets: all phone frames already 48 px or more. 1024 px frames (35) fixed to 48 px: sidebars and top bars there were detached from their components to resize (component adoption lost on those frames). **Desktop exception:** on 1280 px and wider, pointer controls stay 36-42 px (at least 24 px, WCAG 2.5.8).
- EN "Nothing found. Click to clear" (20 layers, was 340x18) is 48 px high.
- Map street labels bound to `color/inkMuted`; the two layers cited in accessibility.md verified bound. The component default in `V3/Map` is still a fixed grey (component request).
- Overlay destinations: 4 807 top-level frames scanned, none 120 px or smaller and none with a direct child outside a clipping, non-scrolling frame. Nested clipping inside dialogs was not checked by this scan.
- P2 "Today" title at 1024/1280, KK and EN: search field narrowed (1024: icon only, 1280: 240 px), title now two lines in all 8 frames (top bars detached there).
- P3 200 % top bar taller than the bar: 36 top bars enlarged; script finds no text above the frame in the 200 % sections.
- Collapsed sidebar in 109 dark 200 %/1024 frames was still light (instance had its own light mode); now follows the frame.
- 200 % coverage extended with 16 layouts in six variants, see "200 % templates". Promo card label "Зарезервировано" hyphenated (RU).
- Link and theme check of the 200 % template sections after this round: 1 242 links, 0 broken, 0 theme mismatches; 50 flows. The full-page link check was not repeated. No Presentation run.

## "Roles and permissions" chip (script finding, checked 2026-12-31)

Not a defect, nothing changed. The chips in RU Dark, KK Light and EN Light lead to `365:228952`, `365:229614` and `365:230276`. These are the same-variant roles screens (RU dark, KK light, EN light by frame text and colour mode), but they sit in the shared section `365:232807` "V3.1 · роли и права", which `verify_variants.py` counts as RU Light. All 24 links on each of the three screens lead back into its own variant. The script should classify these frames by colour mode and text, not by section.

## Triage of `qa-state/fails-control.md` (8 RU Light click failures, 2026-12-31)

All 8 are runner artifacts; no Figma change. Cause: the runner built history from openers that are not a real path (200 % specimens `924:441761`, `924:442114`, `2041:876102`, or a menu frame nothing opens, `171:360832`) and then showed the overlay, or its opener, as a page or missed the opener button. Re-run in Presentation with real openers only (`full31/run.verify8.js`, a copy of the runner with those openers excluded; results in `full31/results/verify8/`): 8 of 8 PASS.

| Frame | Element | Verdict |
|---|---|---|
| `171:423320`, `171:423335`, `171:423350` | Отмена, Подтвердить (6) | artifact, PASS from `127:246063` / `127:246117` paths |
| `1357:509692` | Понятно | artifact, PASS via confirm `670:664485` |
| `1357:509734` | Понятно | artifact, PASS |
| `1357:509935` | Понятно | artifact, PASS via menu `171:360634` from `127:247698` |

- Runner fix needed: exclude specimen frames (200 %, 1024) from openers, and treat overlay frames that nothing opens as unreachable.
- P3 (open): in the 200 % specimens the filter dropdowns that open from them are drawn at 100 % size and float away from their chip.
- Only RU Light was clicked; the other five variants were not clicked for these frames.

## P2: 200 % history frame `3690:785737` (fixed 2026-12-31)

Table cells kept a fixed 52 px height, so date and address overlapped, and the 800 px frame clipped the 900 px side panel. Fixed in all 200 % sections: table cells, rows and headers grow with their text (780 cells), 18 desktop frames that were shorter than 900 px are now at least 900 px, and the history frames have a 16 px gap above «Ограничить». History frames (RU L, RU D, KK, EN, KK D, EN D): `3690:785737`, `3690:809828`, then the four listed by the variant map (`3690:816658`, `3690:820543`, `3690:826473`, `3690:830358`). Script after the fix over 242 frames of the 200 % sections: no child outside its auto-layout container, no desktop frame under 900 px. Viewed: `3690:785737` only. Not clicked in Presentation.
- Also found while viewing `3690:826473`: the old sample house number 42 was still in 88 KK/EN address texts (for example `127:265326`, `127:271343`, `127:277394`, `171:328251`, `645:535943`); all replaced with 24 (sample-data.md X-2).

## 2026-12-31: dispute on an unfinished order, operator side (ZANGAR-FIGMA)

Home Services option A1 (contract from ZANGAR-HOME-SERVICES, not yet in main). Desktop 1440, page `127:245566`. 18 frames per variant, frames named «CT-V3-03a Спор в работе · …». The disputes queue (frame 03 of each variant) has a new item «№Z-101069» that opens the flow.

| Variant | Section | Queue item | Open | Missing action | Confirm complete | Decided complete | Rejected | Conflict |
|---|---|---|---|---|---|---|---|---|
| RU light | `9417:740259` | `9417:746020` | `9417:740260` | `9417:740573` | `9417:743392` | `9417:744650` | `9417:745252` | `9417:744327` |
| RU dark | `9418:401890` | `9418:407569` | `9418:401891` | `9418:402200` | `9418:404966` | `9418:406200` | `9418:406802` | `9418:405883` |
| KK light | `9418:407581` | `9418:413254` | `9418:407582` | `9418:407889` | `9418:410654` | `9418:411888` | `9418:412490` | `9418:411571` |
| EN light | `9418:413266` | `9418:418939` | `9418:413267` | `9418:413574` | `9418:416339` | `9418:417573` | `9418:418175` | `9418:417256` |
| KK dark | `9418:418951` | `9418:424624` | `9418:418952` | `9418:419259` | `9418:422024` | `9418:423258` | `9418:423860` | `9418:422941` |
| EN dark | `9418:424636` | `9418:430309` | `9418:424637` | `9418:424944` | `9418:427709` | `9418:428943` | `9418:429545` | `9418:428626` |

Other states in each section: complete with empty amount, amount error, amount filled, cancel, reject empty, reason error, reject filled, stale card, confirm cancel, confirm reject, decided cancelled, decided by another operator. RU light ids for these, in order: `9417:740889`, `9417:741199`, `9417:741516`, `9417:741831`, `9417:742148`, `9417:742456`, `9417:742766`, `9417:743069`, `9417:743707`, `9417:744024`, `9417:744951`, `9417:745553`.

The conflict (409 `invalid_state`) is reached from queue item «№Z-101071»: fill-in card, submit, «already decided», refresh. Inputs are static: a click on an empty or invalid field opens the filled state. DS components reused; no shared component or variable changed.

Checked by script, six variants: no broken links, no link into a frame of another colour mode, every new frame is a link target, no panel overflow outside the dialog frames (clipped under the scrim). Viewed: RU light missing action and rejected, KK light confirm, EN dark missing action. Language of link targets was not checked separately.

Limits: not clicked in Presentation; not drawn for phone, 1024 or 200 %; the queue item is only on the main frame 03, not on its filtered or panel copies; sidebar dispute badge still shows 3; a dispute opened by a company is not drawn separately; `idempotency_conflict` and `invalid_idempotency_key` are not drawn; new KK strings not reviewed by a native speaker.

## 2027-01-01 ZANGAR-FIGMA: телефонные списки

Добавлено ZANGAR-FIGMA, **владельцем не принято** (так же названы секции и фреймы). Данные на фреймах синтетические (примеры), не из backend.

11 списков 390×844 на вариант (клиенты, администраторы, аналитика, каталог, география, главный экран, маркетинг, настройки, интеграции, обслуживание, каналы уведомлений). «Финансы» не рисовались: телефонный список уже есть (`…21 Финансы · платежи · 390`).

| Вариант | Секция | Меню «Ещё» | Клиенты … каналы (по порядку выше) | Финансы (существующий) |
|---|---|---|---|---|
| RU светлая | `9615:422190` | `127:253928` | `9615:422191`, `422204`, `422217`, `422230`, `422243`, `422256`, `422269`, `422282`, `422295`, `422308`, `422321` | `127:286180` |
| RU тёмная | `9615:424183` | `127:263589` | `9615:424184`, `424197`, `424210`, `424223`, `424236`, `424249`, `424262`, `424275`, `424288`, `424301`, `424314` | `1834:747874` |
| KK светлая | `9615:426171` | `127:273250` | `9615:426172`, `426185`, `426198`, `426211`, `426224`, `426237`, `426250`, `426263`, `426276`, `426289`, `426302` | `1937:803313` |
| EN light | `9615:428159` | `127:282911` | `9615:428160`, `428173`, `428186`, `428199`, `428212`, `428225`, `428238`, `428251`, `428264`, `428277`, `428290` | `1937:806577` |
| KK dark | `9615:430147` | `1486:566872` | `9615:430148`, `430161`, `430174`, `430187`, `430200`, `430213`, `430226`, `430239`, `430252`, `430265`, `430278` | `1937:834189` |
| EN dark | `9615:432135` | `1486:576549` | `9615:432136`, `432149`, `432162`, `432175`, `432188`, `432201`, `432214`, `432227`, `432240`, `432253`, `432266` | `1937:837453` |

Переходы: в меню «Ещё» подключены Клиенты (раньше вёл сразу в карточку 125m), Каталог, Главный экран, Финансы, Аналитика, Настройки; добавлены пункты География, Маркетинг, Администраторы (высота подключённых пунктов 48). Настройки → каналы уведомлений, интеграции, обслуживание; Каталог «Города» → География; первая строка клиентов → 125m.

Ограничения: остальные строки информационные (без шеврона и перехода); действий, поиска и фильтров на этих списках нет; иконки трёх новых пунктов меню повторяют соседние; пункт «Защита и доверие» в меню по-прежнему без перехода (телефонного экрана нет). Проверено скриптом: нет битых переходов, тексты строк в пределах полей, выбранные вкладка и чип в тёмных вариантах не ниже 8.9:1. Скриншоты просмотрены для RU светлой и KK dark; в Presentation не прокликано.

QA новых фреймов (2027-01-01, ZANGAR-FIGMA-NEWFRAMES-QA), дефектов не найдено, Figma не менялась.
- RU светлая, клики в прототипе: 58 проверок — PASS 58, FAIL 0, NOT TESTED 0 (11 списков: нижняя навигация, строка
  клиента, чип «Города», строки настроек; 9 подключённых пунктов меню «Ещё»).
- Остальные 5 вариантов — «проверено скриптом, не прокликано»: по 75 областей нажатия на вариант (меню «Ещё» и 11
  списков), расхождений с RU 0, битых ссылок и переходов в другой вариант 0, тексты списков в пределах ширины кадра.

## 2027-01-01 ZANGAR-FIGMA: промокоды и кампании

Телефонные экраны 390×844, добавлены ZANGAR-FIGMA-CONTROL-PROMO, **владельцем не приняты** (так названы секции и фреймы). Телефонных фреймов по этой теме раньше не было; десктопные есть (`127:249545` кампании, `127:250301` форма, `127:250747` карточка, `127:251769` отключение). Поля и действия взяты из `apps/zangar_control` и API `/api/v1/control/marketing` на origin/main. Данные синтетические.

38 фреймов на вариант. Порядок в секции: промо — список, пусто, ошибка, карточка активный, карточка отключён, новый, редактирование, диалог отключения; кампании — список, пусто, ошибка; «Новогодняя уборка»: черновик, ждёт одобрения, отклонена, одобрена, запланирована, активна, на паузе, завершена, отменена, в архиве; «Осенний ремонт»: черновик без периода, отменена; 12 диалогов; 3 формы кампании.

| Вариант | Секция | Список промокодов | Список кампаний |
|---|---|---|---|
| RU светлая | `9630:426786` | `9630:426787` | `9630:427459` |
| RU тёмная | `9630:431734` | `9630:431735` | `9630:431964` |
| KK светлая | `9630:434155` | `9630:434156` | `9630:434385` |
| EN light | `9630:436576` | `9630:436577` | `9630:436806` |
| KK dark | `9630:438997` | `9630:438998` | `9630:439227` |
| EN dark | `9630:441418` | `9630:441419` | `9630:441648` |

Вход: «Ещё» → «Маркетинг» (существующие списки `9615:422269`, `424262`, `426250`, `428238`, `430226`, `432214`) → добавленные чипы «Промокоды» и «Кампании». «Назад» подключён; ссылки остаются внутри своего варианта. Пустые и ошибочные состояния — отдельные стартовые точки прототипа (из обычного пути недостижимы).

Отклонения от приложения и ограничения: нет поиска, фильтров по статусу и типу, пагинации, KPI-полосы кампаний; поля форм статичны; редактирование не меняет показанные значения; дублирование возвращает на тот же экран; канал в примерах Email, поэтому push-поля (сегмент, креатив) и «допуск расхода» платных каналов не нарисованы; ошибки сохранения и действий (коды `prErr.*`, `mo.err.*`), загрузка и отсутствие прав не нарисованы; цель и согласование в списке показаны переводом (приложение сейчас выводит код); десктопный `127:249545` пишет, что создание кампаний недоступно, а в приложении оно есть — телефонные экраны следуют приложению. Новые KK-строки диалогов и форм взяты из приложения, примеры названий не проверены носителем.

Проверено скриптом, не прокликано (все шесть вариантов): по 126 переходов и 19 «назад», битых 0, в чужой вариант 0, кнопок и строк без реакции 0, текстов за шириной кадра 0. Скриншоты выборочные. В Presentation не прокликано.

## 2027-01-01 ZANGAR-FIGMA: недостающие кадры Home Services

added by ZANGAR-FIGMA, not owner-accepted. Шесть вариантов; проверено скриптом, в Presentation не прокликано. Данные в кадрах демонстрационные. Пункты `needs_frame` из `hs-acceptance/gaps.json`.

| вариант | секция | HS-054 услуга | HS-074 SLA | HS-099 зоны | HS-101 покрытие | HS-110 правила | HS-116 мониторинг |
|---|---|---|---|---|---|---|---|
| RU | `9646:433963` | `9646:433978` | `9647:596858` | `9649:442352` | `9649:443643` | `9647:596998` | `9647:597301` |
| RU тёмная | `9646:435186` | `9646:435201` | `9647:597709` | `9649:444300` | `9649:445587` | `9647:597848` | `9647:598149` |
| KK | `9646:436407` | `9646:436422` | `9647:598557` | `9649:446244` | `9649:447531` | `9647:598696` | `9647:598997` |
| EN | `9646:437628` | `9646:437643` | `9647:599405` | `9649:448188` | `9649:449475` | `9647:599544` | `9647:599845` |
| KK тёмная | `9646:438849` | `9646:438864` | `9647:600253` | `9649:450132` | `9649:451419` | `9647:600392` | `9647:600693` |
| EN тёмная | `9646:440070` | `9646:440085` | `9647:601101` | `9649:452076` | `9649:453363` | `9647:601240` | `9647:601541` |

Телефонная раскладка из компонентов V3.1. Там же состояния: ошибки и заполнение формы услуги, атрибут, переводы; изменение и сохранение правил; фильтры зон и покрытия, создание и редактирование зоны.

Вход и изменения существующих телефонных кадров: «Добавить услугу» в каталоге; чип «Фильтры» в очереди поддержки; чипы «Зоны обслуживания» и «Покрытие услугами» в географии; строки «Правила заказов» и «Мониторинг системы» в настройках.

Отклонения: мониторинг в приложении открывается из профиля и только с правом auditRead, в макете вход из настроек; раскрытие приоритета и SLA показано в листе фильтров, выбор приоритета только закрывает лист; периоды 7 и 90 дней открывают диалог «Вид не нарисован»; выпадающие списки и поиск статичны; схема зон без подложки карты (как в приложении), контуры примерные; редактирование зоны не меняет списки; загрузка, ошибки сервера и режим без права записи не нарисованы. Beauty присутствует только как строка мониторинга «Нет данных», ничего не активируется.

Скрипт: в каждом варианте 23 кадра; битых переходов и недостижимых кадров 0, переходов в чужой вариант и кнопок без реакции 0.
