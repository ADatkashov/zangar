# ZANGAR V3.1 — Pro stream (2026-12-30)

Figma `7kPoFF8gwuCOJSOe2rkZzU`, page "V3.1 — Pro" (`127:202323`). Only this page was edited; V3, other pages and shared
components were not. No existing variable was changed; one prototype collection was added (see "Stage in the
prototype"). Design only: no code, no commits, nothing paid.

## Fixed

### P0
- The urgent order changed from №Z-100052 to №Z-100042 after «Выезжаю». The urgent assignment is now the same order,
  flagged urgent: №Z-100042, faucet replacement, 14:00–15:00, same client, address and photos (90 text layers, all
  variants and specimens, incl. notifications).

### P1
- Stage went back on detail links: en route and arrived screens opened "Принят" details. Added en route and arrived
  details, request-sent and problem-report screens.
- Arrived: the photo chain ended on "in progress". It has its own five screens that return to "arrived".
- Rows for other orders opened №Z-100042 screens (17:00 socket, completed history, income, reviews, dispute). Added 17:00
  details and route map, reports for №Z-100038, 100031, 100035, 100027, a refund screen for 100027, two review details.
- Route map "Открыть в навигаторе" jumped to "en route" from any stage. It now shows a "route opened" hand-off and returns.
- "Отказаться" led to an empty Today although the 17:00 order remained. Added "after decline" and "after completion" Today.
- Money screens' "К следующему заказу" / "На сегодня" returned to the finished order.
- Today tab on en route / arrived / in progress screens returned to "accepted" (direct job screens only, see Not fixed).
- Location switch had no action. Added the "not shared" state.
- Swipe actions had no visible button alternative: every armed slide (120 incl. specimens) now has «Нажать вместо свайпа»
  opening a confirm dialog (28 overlays).
- 200%: bottom-bar labels overlapped. Specimen nav now wraps to two rows at 22 px.
- Beauty: accepted / next / completed rows opened a different appointment. Added accepted 15:00, 17:30, 18:00, completed
  12:00, today and lists after accept / decline.

### P2
- Completed wording: «Выполнено / Выполнены / Выполненные», KK «Орындалды / Орындалғандар», EN "Completed".
- Beauty calendar title follows the tab name («Расписание» / «Кесте» / "Schedule").
- Location text names all viewers, as `ui/localization/sharing.dart` does (client, company, ZANGAR support).
- №Z-100027 was "cancelled" in history but refunded and disputed elsewhere; history now says completed.
- 200%: urgent title broken mid-word, hidden scroll hints, two selected tabs on Schedule, wrapped numbers and weekdays.

## Second pass (same day)

### P1
- Tabs returned to "accepted" from any stage. «Сегодня» on every tab screen, the availability button and order rows in
  Schedule, Orders and notifications now follow the current stage. Order status in those lists follows it too (history
  showed «В пути» while the other lists showed «Принят»).
- The "Дальше · 17:00" row after completion opened №Z-100042. It now opens №Z-100047.
- Money, notification and Beauty shortcuts set the stage back. They now keep it.

### P2
- Urgent stays visible after «Выезжаю»: the order line reads «Срочно · №Z-100042» (KK «Шұғыл», EN "Urgent").
- The 17:00 order has its own stages: set off, on the way, arrived, in progress, finish, waiting for the client's
  confirmation, day finished; each swipe has a tap alternative. No amounts are shown (none exist in the sample data).
- KK 200%: words no longer break inside the word (checked by measuring the longest word against its text box on 150%,
  200%, 320, 360 and 412 frames).
- Bottom-bar labels broke inside the word at 320 wide in all languages and at 390 in KK. Those bars size items to the
  label (targets stay at least 48); bars where labels fit keep equal items.
- Today bodies cut off the last block under the slide action; they now scroll.
- 200% Schedule: the Orders icon looked selected.

### Shared components adopted
- `V3/Logo` (`App=Pro`) replaces the local "ZANGAR Pro" text (158 headers). The Z mark is still a proposal
  (`logo-proposal.md`).
- `V3.1/SlideActionWithAlternative` replaces the slide plus local button (129 places).
- `NavBar/Pro` label wrapping and `JobCard` number-row wrapping come with the components. `V3.1/ChipRow` is not used.
  200% specimens still use the detached two-row nav.

## Third pass: defects found by a Presentation run (same day)

A Presentation-mode run found these after the script checks of the second pass had passed. The script did not check
that a screen sets its stage, that a link stays in its language and theme, or the language of bound text. All fixes are
applied in RU, Dark, KK and EN.

### P0
- «Принять» did not set the stage, so Schedule showed «Новый», Today returned to the unaccepted screen and the 14:00
  row reopened «Принять заказ». Accept, depart, money and finish screens now set it.
- After decline, the «17:00» row opened the declined №Z-100042. It now opens the 17:00 order.

### P1
- 625 links crossed language or theme (specimens and Dark/KK/EN screens into RU light frames); 631 destinations were
  remapped. The graph check now finds 0.
- «Новый заказ» in notifications switched the order to urgent. It now keeps the current order and stage.
- Day figures, payments and Income were stale after completing. Figures match the screen; after cash is confirmed today
  reads 26 500 ₸, Income 101 000 ₸ with the operation listed and no waiting row. The finished-day screen explains that
  №Z-100047 awaits the client.
- KK and EN urgent in-progress Today showed the Russian «Срочно · №Z-100042» (text bound to the RU variable).

### P2
- Income chip «Выполнено» is now «Выполнен» (the count label in the day figures stays «Выполнено»).
- Back from the money screens no longer returns to the irreversible confirmation; it goes to the after-completion screen.
- «Клиент отметил оплату» opens money collection only when payment is due, otherwise the current job.
- The «Заказ принят» toast sat under the slide action; it is now above it (it covers the stage caption while shown).
- KK 390 bottom bar: labels overflowed their items and «Профиль» touched the edge; items now size to the label.
- Russian strings left in KK and EN specimens and on the EN map were translated. Names and addresses used as data, and
  the language names, are unchanged.
- Header wording (en route «Заказ», later «Срочно»): all stage headers read one variable, and the only stage-setting path
  from urgent to plain in the script is signing out and in again. Not reproduced by script; please re-check in
  Presentation.

Added to the prototype collection: `proto/money`, `paid-today`, `income-total`, `awaiting`, `paid`, `pay-notice`.

### Checks after the third pass (script, not Presentation)
- 871 frames, 32 starting points, 5361 click targets: 0 under 48x48, 0 broken, 0 cross-language or cross-theme.
- 0 unreachable frames, 0 frames without an action, 0 section overlaps; 0 taps without a matching condition.
- 0 bound texts in a language other than the frame's.
- Accept, decline, new-order notification, paid notification and confirm-payment paths walked by script in all four
  variants.
- The click-target, broken-link and cross-language counts were re-run after the last edits. The other items above ran
  before the toast was moved and the last KK label and translation edits, which change no links; those edits were checked
  by screenshot samples and a nav width measurement. Contrast was not re-run in this pass.

### P3 (after the third pass)
- Main-flow in-progress header read only «№Z-100042». It now reads «Заказ №Z-100042» (KK «Тапсырыс», EN "Job",
  «Срочно» when urgent) in RU, Dark, KK and EN. Checked by script and one KK screenshot.
- Justified, not changed: after decline the day bar reads «1 В работе, 0 Назначено» while the remaining 17:00 job is
  «Принят». This matches the app: `apps/zangar_pro/lib/ui/dashboard_summary.dart` counts accepted, en route, arrived and
  in progress as «В работе»; «Назначено» counts only jobs not yet accepted (hint «Ждут подтверждения»). Changing the
  figures would show a state the app cannot produce.

### Intentional prototype limitation: one simulated payment
Only №Z-100042 is simulated through payment (today's total, Income total, the waiting row and the new operation). The
17:00 order №Z-100047 stops at «ждёт подтверждения клиента», with no amount, because the sample data has none. A second
payment would need per-order money state and invented amounts for every income screen, and would exercise no screen or
control that №Z-100042 does not. Job status (not payment) is what Schedule, Orders and history show, and it follows the
stage. Signing out and in restarts the demo from the new assignment. To verify in Flutter on real devices: totals with
several paid orders on one day.

## Fourth pass: closing the open P2 items (same day)

| Item | Result |
|---|---|
| Stale state-tour and shared screens | Fixed: history row, state-tour job cards and «Отправить» on problem and reschedule follow the current stage. |
| 17:00 order had no chat, call, reschedule, price, photos, stages, problem report | Fixed: own screens in RU, Dark, KK, EN (chat empty, price, photos and stages as empty states, request-sent), wired from the 17:00 screens. The wrong-order client photos and №Z-100042 screens are no longer linked. |
| 17:00 payment collection and estimate amounts | Justified: the sample data has no estimate or amount for №Z-100047. The price screen says so, and waiting says the company takes the payment. Inventing amounts was rejected. |
| Day figures under the slide at 390x844 | Fixed by tighter spacing and card padding; no text or target was reduced. |
| 200%: content under fixed actions | Intentional: the body scrolls above the fixed action zone; nothing is permanently covered. To confirm in Flutter on devices. |
| 200%: two-row nav | Intentional: five labels at 200% do not fit one 390 row without shrinking or truncating text. |
| 200%: «18-пәтер» wrapped at the hyphen | Fixed with a non-breaking hyphen. |
| Availability sheet over Schedule | Fixed: it is an overlay on the current screen. The old frames were removed. |
| «О приложении» opened Settings | Fixed: an About screen (no version number, none exists in the sample data). |
| Amount tap switched role | Fixed: tap removed. The no-permission role has its own starting point, «Pro — role: company takes payment» (and Dark, KK, EN). |
| Reports for other orders: photos opened №Z-100042 client photos (graded P2) | Fixed: the row is now a count without a link. |
| Reports for other orders: «Этапы и комментарий» not tappable (graded P3) | Justified: it has no chevron and is a summary line; the sample data has no stage texts for those orders. |
| Sizes 360x800, 412x915, tablet portrait and 150% in Dark, KK, EN (graded P2) | Built: sections 26–29, 120 frames. |

Size specimens are static layout proofs. Their links stay in their language and theme but do not carry the order stage.
The 17:00 photo capture is shown only on №Z-100042 (prototype limit: one capture flow).

Script checks: 1027 frames, 84 sections, 36 starting points (the 32 earlier ones plus four role starts), about 6690
targets with 0 under 48x48, 0 broken, 0 cross-language or cross-theme links, 0 dead taps, 0 bound texts in the wrong
language; the only Cyrillic left in EN frames is the language names. Screenshots were sampled (17:00 ready, KK 360, KK
150%, Dark tablet), not reviewed frame by frame. Contrast and text clipping were not re-run on the new frames.
Presentation mode was not run.

## Stage in the prototype

Collection `V3.1/Pro Prototype` (`VariableCollectionId:471:265868`), one mode, additive: `proto/stage` (string) and
strings for the status and order-number texts in ru, kk, en. A screen sets them when shown (after-delay, 1 ms); tabs and
rows use one single-condition action per stage, because the file rejected nested conditions and kept only the first
condition of a multi-branch one. The canvas shows the defaults (accepted, not urgent). A flow started on a screen without
a stage behaves as "accepted".

## Node ids

| Content | RU | Dark | KK | EN |
|---|---|---|---|---|
| Section 16: stages, other orders, Beauty states | `167:291231` | `167:293541` | `167:295843` | `167:298148` |
| Section 17: confirm overlays | `171:365850` | `171:366024` | `171:366188` | `171:366352` |
| 17:00 route map / navigator | `171:414981` / `171:415025` | `171:415241` / `171:415285` | `171:415501` / `171:415545` | `171:415761` / `171:415805` |
| Location not shared | `171:432391` | `171:432537` | `171:432683` | `171:432829` |

Section 25 (17:00 order stages, with its confirm overlays): RU `471:333930`, Dark `471:334724`, KK `471:335518`,
EN `471:336312`. RU frames: ready `471:333931`, en route `471:333942`, arrived `471:333988`, in progress `471:334029`,
review `471:334080`, waiting `471:334094`, day finished `471:334105`.

RU frames inside section 16: details en route `167:291232`, arrived `167:291467`, 17:00 `167:291702`, reports
`167:291824` (100038), `167:291912` (100031), `167:292000` (100035), `167:292088` (100027), today after decline
`167:292575`.

New size specimens: 150% RU `171:400259`; landscape 1280x800 RU `171:401374`, Dark `171:407020`; 200% KK `171:402315`,
EN `171:403430`, Dark `171:406006`; 320x568 EN `171:404545`, Dark `171:405657`. Existing: 320/360/412 `127:211601`,
200% RU `127:212856`, tablet 800x1280 `127:213861`.

## Flow starting points

The 32 original ones are unchanged. Main RU: sign in `127:203712`, job flow `127:202559`, urgent `127:202597`, Beauty
`127:204093`, states tour `127:202501`.

## Script checks (after the second pass, superseded where the third pass differs)

- 871 screen frames, 72 sections, no section overlaps; the 32 flow starting points are unchanged.
- 5357 click targets: 0 under 48x48, 0 broken links, 144 overlay links, 76 in-frame scroll links.
- 0 unreachable frames and 0 frames without an action (size specimens and rejected variants excluded).
- Stage simulation from all starting points (4936 screen/stage states): 0 taps with no matching condition.
- 17:00 screens show no №Z-100042 client, address or service (the only hits are the street name drawn on the map).
- Contrast (solid backgrounds, visible text): 14149 pairs, 12 below threshold, all disabled button labels.
- The link, reachability and contrast script ran before the last bottom-bar layout change; that change was checked for
  item size and label breaks only.
- Screenshots were reviewed for samples only, not for every frame or variant.

## Not fixed

No open P0, P1 or P2 is known to this stream. Intentional limits, each explained above: one simulated payment; no
estimate or amount for №Z-100047; static size specimens; 200% scrolling and two-row navigation; no stage texts for
other orders' reports.

Justified P3, kept as is:
- «Повторить» on the error screen continues to "en route": the screen stages a failed «Выезжаю» from an accepted job, so
  that is the action being retried.
- The unavailable screen's fixed «Принят» belongs to the 17:00 job, which is accepted when that screen is used. Size
  specimens are static by design.

## Not verified

Contrast and clipping on the fourth-pass frames. Presentation-mode click-through of the third-pass fixes (and any full click-through by this stream), real devices, screen readers, native KK wording, Flutter behaviour.

## Differences from the app, to decide before the port

- «Нажать вместо свайпа» and its dialog are new. The slide component already documents tap-to-arm, tap-again; choose one.
- «Отчёт по заказу» on the confirmed-money screen is new (added so the №Z-100042 report stays reachable).
- "Route opened in your maps app" is a prototype stand-in for leaving the app.
- Filter wording «Выполненные» may differ from app strings.
- Sample data is invented: №Z-100035, names, addresses and times in the added reports, client «Данияр К.» for 17:00.
- Beauty is DEV only; the flag seeds do not by themselves keep it off in Production (see `matrix.md`).

## Component requests (Design System stream)

Done by that stream and adopted here: wrapping nav labels, slide with tap alternative, wrapping job card. Still open:

1. `NavBar/*`: items size to the label when an equal share would break a word (320 wide; KK at 390). Set here by
   instance override.

## Progress log (resumable)

### Block A: cross-app data alignment (started)
- Plan: money 100042 to 9 500 and Kaspi QR; AC cleaning 100038 to 100051; 29 Dec mixer 100035 to 100029; Beauty salon,
  specialist, client, price, address, wording (`sample-data.md`); Beauty rescheduled-time acceptance.
- Then block B: build KK Dark and EN Dark for every mandatory screen, re-check prototype limitations, completeness table.

### Block A done (all variants, sections and specimens)
- Money: 100042 total 9 500 (8 000 + 1 500), payment Kaspi QR on confirm/confirmed/changed/report/paid-operation rows;
  AC cleaning to 100051, 29 Dec mixer to 100029; prototype setters now 21 500 / 96 000.
- Beauty: Studio Lumi, Dostyk 85, Aigerim, Zhanna S., manicure 7 000, income 52 000, "awaiting confirmation", "visit in progress".
  New "rescheduled appointment" screens: RU 1486:544037, Dark 1486:544154, KK 1486:544271, EN 1486:544388, opened by the
  "moved" notification row (app: statusAfterReschedule returns accepted to assigned).
- Remaining: script re-check; block B (KK Dark, EN Dark, limitation re-check, completeness table).

### Block B1 done: KK Dark and EN Dark built
- 15 KK and 15 EN screen sections cloned to "... — KK Dark" / "... — EN Dark" (frames `1692:691700`..`1692:695199`,
  `1692:704641`..`1692:707929` and descendants), Dark mode set per frame, links remapped inside the variant, 12 flow starts added.
- RU "states tour" start moved from the variant-comparison frame to `127:202736` (cancelled by client), so RU state screens
  are reachable.
- Script check per variant (RU, RU Dark, KK, KK Dark, EN, EN Dark): 192 frames, 1635 links, 0 leaving the variant,
  0 unreachable, 0 targets under 48x48.
- Remaining: B2 limitation re-check; completeness table; final report section.

### Block B2 done: limitation re-check, checks on changed groups
- No documented limitation turned out to be a defect. One simulated payment (one prototype order), no amount for
  №Z-100047 (`sample-data.md` gives none), static size specimens, 200% scrolling and two-row navigation, no stage texts in
  other orders' reports, «Повторить» and the unavailable screen's «Принят» all stay as documented.
- Contrast and clipping (script), six variants: Beauty sections 102 frames, 1 644 texts, nothing clipped, nothing under
  4.5:1 (3:1 large). Price, finish and 17:00 sections 276 frames, 3 468 texts: only the disabled «Завершить заказ» is low
  contrast (WCAG exempt). Clipping flags there are the header toggle row (its 48 px area is cut by 3 px, text intact, same as
  the older Today header) and rows inside a scrolling body (script false positive).

## Final state of this round (ZANGAR-FIGMA-PRO)

### The two P3 from the click run (marked FAIL in `coverage.md`)
1. In-progress header: **fixed**. It reads «Заказ №Z-100042», not the bare number.
2. Day counters «1 В работе, 0 Назначено» after declining the new job: **not a defect, deliberately unchanged**. The app
   (`apps/zangar_pro/lib/ui/dashboard_summary.dart`, lines 18-29) counts accepted, en route, arrived and in-progress jobs as
   «В работе»; «Назначено» counts only jobs not yet accepted. After the decline one accepted job (17:00) remains. The
   matrix owner should record this as PASS against that rule, after its own re-run.

### Beauty notes
- Superseded note: the client booking №BK-100214 **is** in Pro (the Business salon assigns it to Aigerim); see block C.

### Per-variant completeness

| Screen group | RU | RU Dark | KK | KK Dark | EN | EN Dark |
|---|---|---|---|---|---|---|
| Today / new / job details (2, 3, 4) | 25 | 25 | 25 | 25 | 25 | 25 |
| Price, finish, money (5, 6) | 26 | 26 | 26 | 26 | 26 | 26 |
| Schedule, income, orders tab (7, 8, 7b) | 16 | 16 | 16 | 16 | 16 | 16 |
| Sign-in, profile, states (9, 10, 12) | 48 | 48 | 48 | 48 | 48 | 48 |
| Beauty, DEV only (11) | 17 | 17 | 17 | 17 | 17 | 17 |
| Stages, confirm overlays, 17:00 (16, 17, 25) | 60 | 60 | 60 | 60 | 60 | 60 |
| **Total screens and states** | **192** | **192** | **192** | **192** | **192** | **192** |

Size specimens (13-15, 18-24, 26-29) exist for RU, RU Dark, KK and EN only, unevenly (RU has 320-412, 150%, 200% and both
tablet orientations). KK Dark and EN Dark size specimens were **not built**: not tested for those two variants.

### Changed frames
- New: the 30 «KK Dark» / «EN Dark» sections (384 frames, `1692:691700`..`1692:707929`); rescheduled appointment
  `1486:544037`, `1486:544154`, `1486:544271`, `1486:544388`.
- Data and wording: chat closed, price editor to withdraw dialog, finish review, money screens, report, history, income,
  Beauty screens in every variant and size specimen (RU ids: `127:202960`, `127:203055`, `127:203071`, `127:203097`,
  `127:203122`, `127:203136`, `127:203148`, `127:203160`, `127:203173`, `127:203292`-`127:203412`, `127:203521`,
  `127:203630`, `127:204093`-`127:204283`, `127:204597`, `167:291789`, `167:291824`, `167:292000`, `167:292088`; the same
  positions in the Dark, KK and EN sections).
- Links only: Beauty notification rows; flow starting points (now 48, RU states tour moved to `127:202736`).

### Not verified
Presentation-mode click-through of anything changed this round (all of the above counts as NOT TESTED there), screenshots of
the new dark screens beyond two samples, KK Dark / EN Dark size specimens, real devices, screen readers, native KK wording.
Earlier click-run results do not carry over to changed frames.

### Block C done: Pro Beauty aligned with the Business salon (P2 cross-app, all six variants)
Aigerim's two bookings in Business are now the only two Pro shows today:
- №BK-100214, Алия Н., женская стрижка, 13:30, 60 min, 7 000 ₸, awaiting confirmation (was «Жанна С.», manicure 18:00,
  and the accepted 17:30 pedicure, 12 000 ₸). Rescheduled time is 14:30 (was 19:00, after closing).
- №BK-100218, Сауле, маникюр, 10:00-11:30, 7 000 ₸ (was «Жанна С.», 15:00).
- Lists, calendar day, week count (30 Dec: 2), notifications updated; booking numbers in appointment headers; «Запись
  оформлена салоном» hidden on the client's own booking; the «next» row now opens the 13:30 appointment detail.
- Residual difference: Business shows №BK-100218 already completed with a payment claim; Pro starts from «accepted» and
  walks through start and finish. Past history (29 Dec pedicure, income) is unchanged.
- Changed frames (108): section 11 and section 16 Beauty frames in all six variants, e.g. RU `127:204093`, `127:204137`,
  `127:204180`, `127:204195`-`127:204245`, `127:204261`, `127:204322`, `1486:544037`, `167:292881`-`167:293403`; same
  positions in Dark, KK, EN, KK Dark (`1692:693393`.., `1692:694496`..) and EN Dark (`1692:706335`.., `1692:707438`..).
- Script: no visible «Жанна», 15:00, 17:30, 18:00, 19:00 or 12 000 ₸ left on today's Beauty frames. Two screenshots
  checked (RU detail, KK Dark today). Presentation click-through: NOT TESTED.

### Block D done: status wording and tone, split words, dark specimens (ZANGAR-FIGMA-PRO)
- KK: «Растау күтілуде» and «Жұмыстың расталуын күтеміз» replaced by «Растауды күтуде» (`127:207928`, `471:335686`,
  `1692:692636`, `1692:695007`, `171:402837`, `1359:546240`). The last status says the client has not yet confirmed the
  work; RU still reads «Ждём подтверждения работ», so RU and KK now differ slightly there.
- Awaiting-confirmation tags set to the amber tone: `127:204180`, `127:206485`, `127:208789`, `127:211094`, `1692:693480`,
  `1692:706422`.
- 200% split words fixed: «Материалы» (`127:213411`, `171:406570`, line stacked); weekday labels in the KK and EN income
  chart (`171:403149`, `171:404264`).
- Built 150% and 200% specimens for KK Dark and EN Dark: sections `2378:819634`, `2378:820865`, `2378:822134`,
  `2378:823365` (40 frames), links remapped, none leaving the variant. No split single words found by script.
- This supersedes "KK Dark and EN Dark size specimens were not built" above for 150% and 200% only; 320, 360, 412 and
  tablet specimens are still not built for those two variants.
- Checked by two screenshots per change at most; Presentation click-through NOT TESTED.

### Block E done: full size specimens, static specimen rule, KK work-confirmation status (ZANGAR-FIGMA-PRO)
- KK tag for the RU «Ждём подтверждения работ» state now reads «Жұмысты растауды күтуде» (`127:207928`, `471:335686`,
  `1692:692636`, `1692:695007`); EN already read "Waiting for work confirmation". No identical string was found in Client
  or Business, so the wording follows their «растауды күтуде» pattern.
- Built the missing specimens: KK Dark and EN Dark 320 (`2537:829364`, `2537:835007`), 360 (`2537:829706`, `2537:835353`),
  412 (`2537:829991`, `2537:835638`), tablet portrait (`2537:830276`, `2537:835923`); tablet landscape, which KK and EN
  light also lacked: KK `2537:840615`, KK Dark `2537:842463`, EN `2537:843233`, EN Dark `2537:845081`.
- Every variant now has 70 specimens: 10 key screens at 320, 360, 412, 150%, 200%, tablet portrait and landscape (420).
- **Static specimens:** all prototype links were removed from specimen sections 18-29 (every variant, old and new). They
  are layout checks, not flows. Sections 13-15 stay linked: all their frames are reachable from their flow starts or
  from each other. Flow starts are unchanged (48). This supersedes the unreachable-specimen finding for `2378:*`.
- Script: clipping and split-word flags on the new sections match those of their light or RU sources (scroll areas, map
  labels and the 48 px "Online" label); no screen-by-screen visual check, only two screenshots.

- P3 fixed (ZANGAR-FIGMA-PRO): the price «add line» sheet ran 8 px below the frame. Moved to the bottom edge in `127:203071`,
  `127:205376`, `127:207681`, `127:209985`, `1692:692389`, `1692:705330`; KK checked by screenshot (`127:207681`).

### Triage of `qa-state/fails-pro.md` (ZANGAR-FIGMA-PRO): 3 of 3 not defects
`127:202711` «Не сейчас», `127:203535` and `127:214687` «Сбросить»: the button is at y 764-820 in an 844 frame, inside a
bottom sheet drawn above the tab bar; nothing is clipped (layout read of all three, screenshot of `127:203535`). The runner
appears to take the tab bar top (764) as the visible limit even when a sheet covers it. Figma unchanged; other variants not
re-inspected. These clicks stay to be re-run by the runner owner.
- `127:211927` tab «Сегодня» with stage `arrived` (ZANGAR-FIGMA-PRO): not a defect. The runner screenshot shows the Figma
  player still loading ("This is taking some time… Reload"), so the click did not reach the prototype. The reaction is
  correct (`arrived` goes to `127:202410`, the same as on the main profile screen). Figma unchanged; re-run the click.

### Read-only check: final amount approval (owner decision 2026-12-31; ZANGAR-FIGMA-PRO, RU Light only, Figma unchanged)
**Verdict: does not conform (P1). Completion is possible without an approved amount.**
- 17:00 job: `471:334029` «Работа выполнена» -> `471:334080` («Смета не добавлена: сумм по этому заказу нет», «Завершить
  заказ» active; also via `471:334704`) -> `471:334094` («Суммы нет»). Drawn explicitly.
- Main job: `127:202450` «Работа выполнена» -> `127:203292` -> «Завершить заказ» -> `127:203314` is linked whether or not an
  estimate was sent or approved. The blocked state `127:203305` covers only «pending» and is reached only from the waiting
  screen `127:203136`, not from the job. After «Отклонена» (`127:203160` -> «К заказу») completion is also open. No blocked
  state for «no estimate» or «rejected».
- Sequence is drawn: propose `127:203035`/`127:203055`/`127:203122` -> waiting `127:203136` -> approved `127:203148` ->
  complete `127:203292`. Client: approve `127:103664`, `127:103853` («Подтвердить смету»/«Отклонить») -> confirm work
  `127:103682`, `127:103878` -> pay `127:103703`.
- Proposed fix: gate `127:203292`/`471:334080` on an approved estimate (blocked state for none/rejected/pending with
  «Предложить смету»), give №Z-100047 an amount and approval, drop the «суммы нет» wording.

**Beauty, «от» price with client confirmation of the final amount: not drawn.** «От» prices appear in Client `127:104758`
and Business `127:142701`, `127:143971` («от 15 000 ₸»). Business finishes with a single «Завершить» (`127:143928`), Client
`127:104955` only asks to confirm the visit and payment of a fixed 7 000 ₸; no screen to enter or confirm a final amount was
found (text search of the main RU sections).

### Block F done: completion requires an approved amount (ZANGAR-FIGMA-PRO, all six variants)
- New variable `proto/estimate` (`VariableID:9035:83582`: none, pending, approved, rejected; default none). Set by the
  waiting, approved and rejected price screens; «Отозвать» in the withdraw dialog sets none.
- «Работа выполнена» (in-progress screen and its confirm overlay) opens the review only when approved; otherwise the
  blocked screen for none, pending (`127:203305` and counterparts) or rejected. «Предложить смету» opens the editor.
- New blocked screens (no estimate / rejected): RU `9035:83583`/`9035:83638`, Dark `9035:83763`/`9035:83815`, KK
  `9035:83932`/`9035:83984`, EN `9035:84101`/`9035:84153`, KK Dark `9035:84270`/`9035:84322`, EN Dark
  `9035:84439`/`9035:84491`.
- №Z-100047 has an approved estimate of 5 000 ₸ (invented sample value; `sample-data.md` and other apps must adopt it):
  review, waiting-for-confirmation and price screens (`471:334080`, `471:334094`, `1357:512738` and counterparts).
- Changed: in-progress `127:202450`, overlay `171:365908`, price screens `127:203136`/`203148`/`203160`, withdraw dialog
  `127:203186` button, and counterparts. Links from the gate screens stay inside the variant (126 checked, 0 leaving).
- No 320 or 200% frames of the finish flow exist. Three RU screenshots checked; Presentation click-through NOT TESTED,
  so the earlier main-flow run must now go through propose, send and approval before «Работа выполнена».

## 2027-01-01 ZANGAR-FIGMA: выходные дни (ZANGAR-FIGMA-PRO-TIMEOFF)

Contract (origin/main, Home Services #1242, `TimeOffBook`, openapi): `GET/POST /api/v1/pro/time-off`,
`DELETE /api/v1/pro/time-off/{timeOffId}`. Body `{startsOn, endsOn}`, whole days (Asia/Almaty), no reason field. GET
returns current and future periods. Errors: 422 `invalid_time_off` (end before start or before today, start more than
31 days ago, end more than 2 years ahead), 409 `too_many_periods` (50 current and future), 404 `time_off_not_found`,
403 `not_a_specialist`. **No overlap check or error exists: overlapping periods are accepted**, so no overlap state is
drawn. Orders already assigned stay assigned.

New sections "7c · Days off — <variant>" at y 37392, 390x844, seven frames each (list, add period, delete confirm,
empty, invalid range, limit, already deleted):

| Variant | Section | list / add / confirm / empty / invalid / limit / not found | Entry row on schedule day |
|---|---|---|---|
| RU | `9613:84520` | `9613:84521` `9613:84650` `9613:85740` `9613:84777` `9613:84904` `9613:85031` `9613:85158` | `9613:85764` in `127:203425` |
| Dark | `9613:85852` | `9613:85853` `9613:85860` `9613:85899` `9613:85868` `9613:85874` `9613:85883` `9613:85892` | `9613:86415` in `127:205730` |
| KK | `9613:86427` | `9613:86428` `9613:86435` `9613:86474` `9613:86443` `9613:86449` `9613:86458` `9613:86467` | `9613:86990` in `127:208034` |
| EN | `9613:87002` | `9613:87003` `9613:87010` `9613:87049` `9613:87018` `9613:87024` `9613:87033` `9613:87042` | `9613:87565` in `127:210339` |
| KK Dark | `9613:87577` | `9613:87578` `9613:87585` `9613:87624` `9613:87593` `9613:87599` `9613:87608` `9613:87617` | `9613:88140` in `1692:692743` |
| EN Dark | `9613:88152` | `9613:88153` `9613:88160` `9613:88199` `9613:88168` `9613:88174` `9613:88183` `9613:88192` | `9613:88715` in `1692:705685` |

Flow: entry row -> list -> period row -> confirm overlay -> empty -> add -> «Сохранить» -> list. 48 reactions checked by
script, none leaves its section; back arrows use BACK. DS parts: AppBar Back, NoticeLine, ListRow, SummaryLine,
DatePicker, Button, State/Empty, the confirm dialog of section 17. Sample dates 11–13 January 2027 are invented.
Limits: date-picker cells are not clickable (static sample range); the three error frames are state specimens with no
incoming link; the date picker was resized per instance to fit 390. Screenshots: RU, KK Dark, EN sections and RU/KK
schedule; Presentation click-through and 320/200% frames NOT TESTED / not drawn.

QA новых фреймов (2027-01-01, ZANGAR-FIGMA-NEWFRAMES-QA). Найден дефект: у стрелок «назад» не было ни одной реакции
(фраза выше про BACK тогда не соответствовала файлу). Исправлено: BACK добавлен на 36 стрелок (6 фреймов × 6 вариантов).
- RU светлая, клики в прототипе после исправления: 16 проверок — PASS 13, FAIL 0, NOT TESTED 0, не применимо 3
  (стрелки на трёх фреймах-состояниях ошибок: входящих переходов нет, истории для BACK нет).
- Остальные 5 вариантов — «проверено скриптом, не прокликано»: по 16 областей нажатия на вариант (кадры секции и строка
  входа), расхождений с RU 0, ссылок вне секции 0.

## 2027-01-01 ZANGAR-FIGMA: заказ в работе (ZANGAR-FIGMA-PRO-INPROGRESS)

Added by ZANGAR-FIGMA, not owner-accepted (the same note is on the canvas above each frame). Phone frame "job details,
work in progress", 390x844, built from the V3.1 "details (arr)" frame plus the StageBar, three rows and gated slide
action of Today "in progress". None existed before (only the Today card).

| Variant | Frame | Start-work confirm overlay (copy) |
|---|---|---|
| RU | `9625:87162` | `9625:87273` |
| Dark | `9625:87286` | `9625:87397` |
| KK | `9625:87410` | `9625:87521` |
| EN | `9625:87534` | `9625:87645` |
| KK Dark | `9625:87658` | `9625:87769` |
| EN Dark | `9625:87782` | `9625:87893` |

Entry: the slide and tap alternative on "details (arr)" and "request sent (arr)" (the original confirm overlays are
shared with Today "arrived" and still lead to Today), and the current-job card on Today "in progress". Back is BACK.
"Work completed" keeps the Home Services gate: review only with an approved estimate, blocked screen for none, pending
or rejected. One client card and one route button. Section 17 of each variant was widened to 3930.

Differences from the Flutter app (origin/main): header is "Заказ №Z-100042" as on the sibling frames (the app says
"Активный заказ"); "Stages and comment" has a backend API (`/api/v1/pro/jobs/{id}/stages`) but the app does not call it;
the app shows a button, not a slide, and has no bottom gate screen. Sample values are those already on the page.

Checked by script in all six variants: entry links, destinations stay in the variant, no broken links, targets at least
48. Screenshots: RU and EN Dark. Presentation click-through (RU Light included) NOT TESTED; no 320/200% frames.
## Flutter port: client, call, route, reschedule, problem report, disputes

Compared with the RU light frames at 390x844; captures come from `apps/zangar_pro/test/support/v31_comms_captures.dart`
(light, Dark and KK 200% at 320). Not checked on a device.

| Frame | Kept differences and reasons |
|---|---|
| `127:202880` client and call | The address row and map buttons stay: they are the way to the route from here. «Написать» appears only when chat is available. After a confirmed test call a snackbar says that nothing was connected. The job screen and Today still ask for the call first and then show its result. |
| `127:202836` route | Map controls, the distance (only when it is known), copying the address, the customer's note and «Открыть на карте» stay. Without a customer point the screen says so. |
| `127:202982` reschedule | The default date is tomorrow, from the device clock. |
| `127:202993` problem report | None. |
| `127:204048` disputes | The second line is the status and the dispute reason the API returns. |
| `127:204053` dispute | No «Фото» row: the Pro API gives no way to open dispute photos. The booked time stays under the status. |

Gaps:
- No frame for an empty dispute list, or for a decided or rejected dispute: the shared empty state and the same entries are used.
- Chat (`127:202890`–`127:202960`) is drawn by `packages/zangar_chat`, which this port did not change. Its header, bubbles,
  quick replies, empty state and closed-chat notice still differ from the frames.
- At 320 and 200% the title of `ZV31Dialog` breaks inside a Kazakh word. The component is shared and was not changed.

## 2027-01-01 ZANGAR-FIGMA: недостающие кадры Home Services

added by ZANGAR-FIGMA, not owner-accepted. Шесть вариантов; проверено скриптом, в Presentation не прокликано. Данные в кадрах демонстрационные. Пункты `needs_frame` из `hs-acceptance/gaps.json`.

| вариант | секция | PR-HS-063 (мой рейтинг) | PR-HS-082 (нет активных заказов) |
|---|---|---|---|
| RU | `9645:248406` | `9645:248411` | `9645:248505` |
| RU тёмная | `9645:248623` | `9645:248628` | `9645:248722` |
| KK | `9645:248839` | `9645:248844` | `9645:248938` |
| EN | `9645:249055` | `9645:249060` | `9645:249154` |
| KK тёмная | `9645:249271` | `9645:249276` | `9645:249370` |
| EN тёмная | `9645:249487` | `9645:249492` | `9645:249586` |

Вход и изменения существующих кадров: в «Отзывы» добавлена кнопка «Мой рейтинг»; в кадре завершённого дня (`471:334105` и варианты) вкладка «Заказы» теперь ведёт на пустой список активных. Счётчики чипов «Все» и «История» на остальных экранах — статичные примеры.

Скрипт: в каждом варианте 2 кадра; битых переходов, переходов в чужой вариант, недостижимых кадров и кнопок без реакции в новых кадрах 0.
