# ZANGAR-PRO — agent state

Permanent identifier: **ZANGAR-PRO**. Scope: the specialist app `apps/zangar_pro` (Home Services, Beauty, later
verticals) and the backend behaviour it depends on. Every report starts with the identifier. Branch:
`claude/nice-ride-6kxc0v` (an isolated cloud clone).

## Rules in force

- On 2026-12-31 the owner allowed porting the Pro screens from Figma V3.1 now, without waiting for mockup acceptance.
  Shared tokens, fonts and components stay with ZANGAR-FLUTTER-DS.
- Shared design system only; shared contracts are agreed with their owners (ZANGAR-FIGMA, -FLUTTER-DS, -CLIENT,
  -BUSINESS, -BEAUTY, -QA).
- Merge only with green required CI and review. No Beauty in PROD, no production operations, no paid resources.

## Current task (2026-12-30): audit and defect fixes, PR #1106

Fixed on the branch:

| Severity | Defect | Test |
|---|---|---|
| P1 | `GET /api/v1/pro/jobs` kept the 200 oldest jobs; new assignments vanished after a long history | `ProJobListApiTest` |
| P1 | A cancelled photo upload was still confirmed into order evidence | `photos_test.dart` |
| P2 | Unreachable Identity during token refresh, or a timeout, showed a generic failure instead of offline | `jobs_api_test.dart` |
| P2 | Estimate units shown in Russian in KK and EN | `estimate_unit_test.dart` (helper only) |
| P2 | Beauty push popped open forms without asking | `beauty_test.dart` |
| P2 | Beauty push registration lost to an outage was never retried for a two-domain specialist | `beauty_test.dart` |
| P2 | Leaving during a photo upload silently lost failed photos | `photos_test.dart` |
| P2 | Inbox shortcut always opened the Home Services feed | none |
| — | Independent review of the PR: six findings in these fixes, all addressed | `photos_test.dart`, `beauty_test.dart` |
| P2 | Beauty refusals `has_active_bookings`, `specialist_deactivated`, `account_restricted` shown as generic error | none |
| P3 | Reschedule offered a past date for an overdue order; picker broke beyond 60 days | none |
| P3 | White text on selected chips in the dark theme | none |

Overlap: PR #1094 (marketing) also edits `app.dart` and the Beauty strings (one added line each).

## Verification

- Local, Flutter 3.50.1: `flutter analyze` clean; `flutter test` 425 passed, 64 skipped (capture tests). Baseline on
  `169f703`: 421 passed, 64 skipped.
- Local, Docker PostgreSQL: full Home Services suite 733 tests, 0 failed, 1 skipped. Maven Central answered 429, so Gradle ran with
  an init script pointing at Google's Maven Central mirror (not committed).
- Not verified: DEV, a real device, iOS, visual captures.

## V3.1 port (from 2026-12-31)

| Screen (Figma page «V3.1 — Pro», RU Light) | State | Evidence |
|---|---|---|
| Today: stages `127:202325`–`127:202450`, new assignment `127:202559`, unavailable `127:203593`, empty `127:204344` | ported | `today_test.dart`, local captures `pro10`, `pro13`, `pro14` of `design_shots_test.dart` |

Design review of the DEV empty state (2026-12-31 frames `127:204344`, dark `127:206649`, Beauty chip `127:204093`):
the art of node `127:204373` is exported to `apps/zangar_pro/assets/today_empty.png` on its two circles; the bell is the
bare `ZV31IconButton` with the accent dot; the date uses Golos Text; «Выполнено»; with two domains a chip left of
«На линии» replaces the full-width control on «Сегодня» (other tabs keep it). Two compare rounds with captures
`v31_today_empty*` (host only, not DEV or a device).

Deviations of Today: no Z mark (the logo is not approved by the owner); the opened domain menu has no V3.1 frame
(Material popup menu); the chip moves above the availability control below 360 px or at large text; the bottom bar is the shared `ZV31NavBar.work`;
no «Срочно» tag (the job has no urgency); no client photo thumbnails on a new assignment; the master greeting is gone, as in the mockup. Not checked
on a device or DEV.

Job details of an accepted job (`127:202813`): ported; captures `v31_job_accepted*`, `maps_test.dart`, `ui_test.dart`.
Deviations: the chat stays a row with its unread badge instead of the card button; client photos keep their titled
card; no «Срочно» tag (no urgency in the job); the calendar entry stays where the platform offers it. A job of another day also
shows its date, and the materials flag keeps its line. The depart confirm screen (ref 28) is no longer reached; its
branch in `job_action_screen.dart` is to be removed with the other job states. 
New assignment (`127:202765`) and decline (`127:202659`): ported; captures `v31_job_assigned*`, `v31_job_decline*`.
Accept is one press, as on «Today». Deviations: the call button stays on the address row (the map screen has no client
card without coordinates); reschedule and problem stay as text buttons; the route is one tap deeper, on the map screen.
Left to remove with the other job states: the unreachable accept and depart branches of `job_action_screen.dart`.
Cancelled (`127:202736`) and no longer assigned (`127:202747`): ported; captures `v31_job_cancelled`,
`v31_job_gone`. Deviations: a cancelled order offers no map or client screen, as in the mockup; the drawing on the
second state is a plain icon (no approved asset).

Job on the way (`167:291232`) and on site (`167:291467`), completed report (`127:203412`), before/after photos
(`127:203188`–`127:203272`), photo viewer (`127:202830`): ported; captures in `design/verification/pro/v31-jobstates/`.
Gaps: no «Возникла проблема» on a completed job (the API refuses it). Deviations: payment and estimates sit
behind «Смета и оплата»; chat stays the shared `zangar_chat` entry.

Client and call (`127:202880`), route (`127:202836`), reschedule (`127:202982`), problem report (`127:202993`),
disputes (`127:204048`, `127:204053`): ported; captures `v31_comms_captures.dart`. The dispute screen has no photo row
(the Pro API cannot open dispute photos). No frame for an empty dispute list or a decided dispute. The chat screen itself
is drawn by `packages/zangar_chat` and is not ported. New KK and EN strings have had no language review.

Orders and filters (`127:214632`), notifications: ported; captures `orders_v31_shots_test.dart`. Opening notifications
no longer marks them read (the frame has a button); the filter has period and sort only, so there is no
cancelled-only view; the chips wrap instead of scrolling; default sort stays «По статусу».

None of these is checked on a device or DEV. The registry statuses are not raised.

Days off (section «7c · Days off», `9613:84520` and the Dark, KK, EN, KK Dark, EN Dark variants): built on
`GET/POST/DELETE /pro/time-off` (HS #1242); entry row on the schedule day. Tests `time_off_test.dart`; captures
`design/verification/pro/v31-timeoff/` (two compare rounds, host only, not DEV or a device). Deviations: month arrows
in the date picker (the frame draws a still month; an end is picked by a second tap, an earlier one gives the
invalid-range frame after the server refuses it); start and end show a dash and «Сохранить» is off before a day is
picked; a year is added to dates of another year; the dialog gap and scrim are those of the shared `ZV31Dialog`.
Not drawn in V3.1: loading, load error, and a failed save or delete for another reason (own neutral texts, no language
review). There is no overlap state: the server accepts overlapping periods.

Fonts: Manrope (owned by ZANGAR-FLUTTER-DS) lacks Kazakh ғ қ ң ұ ә; reported to the coordinator on 2026-12-31. From
the code (not checked on a device): Pro uses the theme without `bundledFonts`, so the brand fonts likely do not resolve
on devices; move Pro to `bundledFonts: true` in its own change after the fallback fix in `zangar_design`.

## Open findings (from the audit, not fixed yet)

Pro app:
- Deactivated or restricted Beauty specialist on a new install: the workspace probe answers "unknown", so the Home
  Services "not linked" screen shows with a retry banner. A remembered Beauty workspace now says why and offers sign-out.

Home Services backend:
- A specialist removed from a job gets no notification (also Beauty).
- Masked call is allowed on completed and cancelled jobs (provider is still a mock).
- A work photo reserved before completion can be confirmed after it (to decide whether intended).
- Restricted specialist gets `not_a_specialist` on payment endpoints instead of `account_restricted`.
- "Today" income counts by slot date on Home and by confirmation date on Income; month totals cover 40 jobs.

Missing contracts (need an owner or another agent):
- Specialist time off and vacations in Home Services; Beauty time off cannot be requested by the specialist (Business).
- Payout history and earnings summary (Control, Business own the rules).
- Structured reschedule decision, photo delete: `BLOCKERS.md`.
- Beauty chat, photos, estimates, payments, location: no API (ZANGAR-BEAUTY).
- No `integration_test` in the app (QA gap G-04).

## Home Services answer on the missing contracts (2026-12-31)

Taken by ZANGAR-HOME-SERVICES (backend, shapes follow with each PR): time off (after the DB migration V130), work
photo delete, weekly hours in `/pro/schedule`, removal notification (HS only; Beauty is ZANGAR-BEAUTY's), no call
session on closed jobs, `account_restricted` on payment endpoints, one basis for Today and Income. Payout history is
skipped for now; the structured reschedule decision comes later, with Business.

Endpoints that exist and Pro still does not call: `PUT
/pro/jobs/{id}/estimates/{estimateId}` (edit), `/pro/verifications`. Relayed by ZANGAR-ORCHESTRATOR: the owner chose that an order is
completed only after the customer approved the final amount; Pro says so on a 409 `estimate_required` (backend not
on DEV yet, timing to agree with Home Services).
The completion screens were ported after ZANGAR-FIGMA's block F (blocked states `9035:83583`, `9035:83638`).

## Merged 2026-12-31

#1162 (`0d8f28b1`, Today and accepted job screens, push cold-start taps) and #1198 (`12b1948d`, DEV walker; merge
approved by the owner). Neither is verified on a DEV device yet.

## V3.1 theme for the whole app (2026-12-31)

The Home Services app now runs on `zangarV31Theme(ZV31Family.work)` (Golos Text, V3.1 work colours, light and dark);
`ProPalette` takes its values from the same tokens. The Beauty shell is unchanged. Theme and layout are different
things:

- **V3.1 theme and V3.1 layout** (host captures only, `design_shots_test.dart`):
  Today, new assignment, decline, accepted job, cancelled order, no longer assigned (`v31_job_*`); estimate, completion
  review and its blocked states, payment (`price_*`, `127:203034`, `127:203187`, `127:203292`); schedule day, week,
  month, history, company hours, availability (`schedule-*`, `127:203424`); income, reviews, review detail
  (`127:203630`, `127:203922`, `127:203931`); sign-in, SMS code, profile screens, account and load states (`v31_*`,
  `127:203711`, `127:203882`, `127:204331`).
- **V3.1 theme only, V2 layout**: the chat screen (`zangar_chat`). Rating has no V3.1 frame.

Deviations of the new ports:
- Completion gate: the job has no `priceType`, so Pro treats an order with a server amount as completable; the server
  decides (409 `estimate_required`).
- Schedule: the tab no longer has the availability card (it is on Today), company hours card (Profile) or a free date
  picker (use Month). History is a pushed screen. No vacation or day-off frames were found.
- Income: refunded payments are listed and the total counts amount minus refunded. No payout history (no API).
- Reviews keep the rating link and star filters; empty-state art is drawn from icons.
- Sign-in and states: no 3D artwork or new logo; language and theme stay full screens. No work-schedule row on company
  and no sign-in number on my data (not in the API).
- The DEV walker and estimate chain scripts follow the new buttons; they have not run on an emulator yet.

## Job in work, stages and profile leftovers (2027-01-01)

- Job details in work (`9625:87162`; dark and KK/EN variants, not yet owner-accepted): one client card, stage bar,
  route, price / photos / stages rows, client photos, note, problem link, slide «Работа выполнена» with the tap
  alternative. Completion keeps the gate: review with an approved amount, blocked screen otherwise.
- «Этапы и комментарий» (`127:203280`) over `/pro/jobs/{id}/work-report`, `stages`, `master-comment`; its row is on
  the job in work, Today and the completed report (there only when something was written).
- Profile (`127:203883`): «Отзывы и рейтинг», nothing under Help. Notifications, language, theme, about, sign-out and
  the salon code are under «Настройки», disputes and support under «Помощь и поддержка», work hours on Schedule.
- Review rows (`127:203922`) carry no order number (the review's own screen does). The score and service stay: the
  frame has them.
- Schedule day: the working-time line uses the company's days and the specialist's `ownDays`. With neither set the
  API gives no hours, so there is no line (data gap, probably the DEV case; not checked).
- Evidence: `design/verification/pro/v31-inwork/` (host captures, two compare rounds, not DEV or a device);
  `job_in_work_test.dart`, `work_report_api_test.dart`, `own_hours_test.dart`.
- Deviations: Material icons in the rows; the card has no short problem line (no field; the client note is shown
  below); the materials line stays; estimates open on a price screen and the stage name is asked in a dialog (no
  frames); a saved comment cannot be cleared (server `NotBlank`); the profile keeps the completed-orders tag, reviews
  keep the rating link and filters.
- The DEV capture script slides completion and follows the new profile paths; not run on an emulator.

Not verified on DEV or a device. At 320 dp with text scale 2.0 some titles wrap tightly in the app bar.

## After #1359 (2027-01-01)

- Merged: #1359 (`f994daf9`), #1370 (`f2450bbd`, opt-in capture tests follow the V3.1 screens; all 52 passed locally).
- DEV: capture run 53166436097 (APK 53164681649, `main` `f994daf9`): job in work, «Этапы и комментарий», profile,
  empty days off. Not seen: the «Рабочее время» line on the schedule (hidden without company weekly hours or when
  reading them fails; which one is not established). Days-off add and remove passed in ZANGAR-QA's DEV regression (run 53161037584,
  `docs/quality/DEV_ACCEPTANCE.md`).
- ZANGAR-FIGMA: major items closed. Job header now uses the V3.1 back app bar (frame 9625:87162, host capture only).
- Kept: date line on a job that is not today; no problem line under the client name (the customer note keeps its own
  block, so a long note is not cut); third profile tag; «★ 5 · услуга» in reviews (frame 127:203922).

## Home Services screens against V3.1 (2027-01-01, host captures only)

Owner: Home Services screens first. PR-HS-001..089 were compared with their frames in host captures (not on DEV or a
device) and fixed in three batches: #1401 (001-027), then 028-054, then 055-089.

Kept on purpose: no Z mark (not approved); working controls the frames do not draw (reschedule/problem on an assigned
job, estimate description and kind, photo evidence link, retry/remove of a failed upload, week navigator, FAQ under
support, review star filters, «128 заказов» chip); line icons instead of 3D art where the art was not exported; no
problem row on a completed job (the server refuses it); dispute photos (no Pro API).

Open: 003 foot button needs the shared `zangar_phone_signin`; 007 has no separate server state; 008 extra «Что делать?»
card (asserted by a test, owner's call); `ZV31SlideAction` in `zangar_design` still opens the old dialog (Pro uses its
own `SlideAction`); bottom bar labels break at 200% Kazakh text; price, payment and stages screens keep the old header
(no frame). Native launch screens and white cold-start frames need a device check. Changed screens were not looked at
in dark, KK, EN or large text beyond the automated tests.

## DEV evidence and V3.1 rule (2027-01-01)

Owner rule: blocks that a screen's V3.1 frame does not show are removed without asking.

- DEV captures: 53195660336, 53203200526 (45 light screens). ZANGAR-FIGMA on 53203200526: 34 Pro screens match
  (ledger `docs/design-system/v3.1/hs-acceptance/pro.json`). Dark, KK and EN were not looked at.
- Merged after the captures: #1434 and #1439 (070, 073, 076, 033, 086), #1454 (021, 024). 021 and 024 are not
  recaptured. This replaces the «kept on purpose» entries below for reschedule/problem on an assigned job and the FAQ.
- Effects of the removals: the biometric lock can be turned off only by signing out; a remembered navigator cannot be
  changed in settings; no chat, reschedule or problem report before accepting a job; no calendar export.
- 070 (ZANGAR-ORCHESTRATOR, 2027-01-02): the marketing consent row is off Settings. It is a row of the screen
  «Уведомления» opens (consent withdrawal, `docs/marketing/MARKETING_SECURITY.md`); that row is in no Pro frame.
- Salon code (ZANGAR-ORCHESTRATOR, 2027-01-02): the settings row is removed (not in 127:203942). Screen 127:204295
  stays; a specialist linked to a Home Services company has no entry to it. The only entry left is the
  waiting-for-link screen and the Beauty profile row «Подключить салон по коду» (127:204283), which salon members see.
- Open: 061/063 need a published DEV review (ZANGAR-QA); 074 needs a device with a screen lock; the job tour still
  runs out of time before some states.

## Next actions

1. PR #1106 merged 2026-12-31 (`de512f2`).
2. Client problem photos on the job (ref 21/24 screens): the customer's photos are listed and open full screen.
   Evidence: `design/verification/pro/ref21-client-photos.png`, `ref24-client-photos.png`, `test/client_photos_test.dart`;
   local run 431 passed, 64 skipped. No owner reference shows the block (recorded deviation). Not DEV or device verified.
3. PR #1132 merged 2026-12-31 (`c029bb0`). Next PR: a later push opens its job while the feed is open, Beauty visit
   buttons wait for the new state, location "last sent" shows city time. Local run 439 passed, 64 skipped.
   The accept-to-completion flow is already covered by `test/ui_test.dart`; a device `integration_test` is still missing.
4. Backend: removal notification, call status limit.
5. DEV verification of the Pro walker once new APKs exist.
6. Port the chat screen (with the `zangar_chat` owner); Beauty screens last.

## Sign-in, estimate and photos to V3.1 (2027-01-02, ZANGAR-FIGMA verdicts on run 53246833748)

- 127:203725: no language row (the app follows the device language until sign-in; it is changed in settings), «Получить код» at the foot. Kept: Passkey sign-in (ADR-009 amendment), no Z mark (not approved).
- 127:203055: no kind switch and no description. The app sends `extra` once an `estimate` is approved, else `estimate`.
- 127:203188: no «Фото-подтверждение» add line; evidence photos that already exist are still shown.
- 127:203412: the chat row appears only when the order has a chat to read; «Возникла проблема» is absent because the server takes a report only for an active job.

## DEV captures on APK 41aa9cd8 (2027-01-02)

- 53254432004 (specialist …0003): the #1512 screens, problem, reschedule, stages, today-working, general tour.
- 53253662340 (`chain_step=pro-empty`): empty notifications, orders (new, active, history), reviews, Today.
- 53254135882 (`chain_step=pro-unlinked`): «Ожидание подключения».
- Not yet captured: 010/029/031 (a «В работе» order with an unanswered estimate covers the accepted one on Today), 025/043/045/049 (`chain_step=pro-order-states`).

## Waiting for company to V3.1 127:203775 (2027-01-02)

- Lock artwork (frame layer 127:203790), «Проверить снова» and «Выйти». The «Принять приглашение компании» and support buttons are removed; «Проверить снова» now also accepts a pending invitation (B13, verified phone, idempotent).
- Kept in Beauty builds: «У меня есть код салона», the only way for an unlinked account to the code screen (127:204295).

## Headers and DEV frames (2027-01-02)

- The last V2 headers (boxed back tile: stages, photo viewer, payment confirmation, paid order, gone job, price, report money) now use `V3/AppBar`.
- Captured: 025 (Z-100253), 043/045, photo viewer (run 53262175935); 005 after #1533 (run 53261822161).
- 127:203272 (049) is the preview before upload (`photo_preview_screen.dart`), which needs a gallery pick: not captured yet. Also open: 010/029/031 (Today with an accepted order).

## Handoff (2027-01-02, 07:45 UTC)

- Merged since the last handoff: #1512, #1516, #1530, #1533, #1540, #1545, #1548, #1553.
- DEV runs for ZANGAR-FIGMA: 53262175935 (025, 043, 045, photo viewer), 53266738555 (049 preview before upload, gallery source: second action «Выбрать другое»).
- Next: ZANGAR-FIGMA's verdicts; 010/029/031 (Today with an accepted order: Z-100242, once Z-100243 and Z-100161 no longer cover it — needs the estimate withdrawn and the orders finished on DEV); 001 splash frame.
- Kept deviations: Passkey sign-in (ADR-009), no Z mark, salon code on the waiting screen in Beauty builds, no «Возникла проблема» on a completed order (server accepts it on active orders only).

## Deviations kept (2027-01-02)

- 083 history empty: the frame draws a pushed «Заказы» screen; frames 127:214648 and 9645:248505 show history inside the Orders tab, as the app does.
- 040 edit line sheet: no unit picker, as 127:203097; a unit is changed by deleting the line and adding it again.
- 006/008/009 (127:203803, 203842, 203862): the frames' art; 008 has no «Что делать?» card and no retry button, the page is re-read by pulling it down (the card and button are in no frame).

## DEV captures (2027-01-02, APK f76894b0)

- 53277055586 `pro-today`: 010/029/031 (Z-100242 departed and arrived), 040, 026, 057. Estimate preview and the photo upload states were not captured.
- 53278062334 006, 53278341587 008, 53278651698 009 — before the fix above; 006 showed the tab bar after a second reload.
- 007 not captured: +77019990007 answers with the «waiting» state.
- 007 (127:203822): «waiting» and «not linked» are one server answer (403 `not_a_specialist`), so «not linked» shows after «Проверить снова» found no company.
- 026/027 (127:202836): «Маршрут» opens the route screen; its button offers the navigators.
- «Сегодня» domain chip stays: it is frame 127:204103 and shows only for an account with two domains.
- 029: before sharing is switched on the card carries the consent text, longer than the frame's «on» state.

## DEV captures (2027-01-02, later)

- 53286324708 008, 53286652649 009, 53286918030 007; 53287280690 059 and 041 (matched by ZANGAR-FIGMA).
- 53292783025 (APK 09136d4e): 026/027 (matched), photo source sheet, upload error dialog.
- 53293775414 `pro-solo` (Home Services only master, Z-100271): 010, 029, 031, 033, 086, 001 splash.
- Photo upload failed (127:203228): the dialog is removed, the failed row says it in place. Kept deviation: the row keeps «Повторить» and «Убрать», because nothing resends by itself.
- 029: the «location is shared» bar stays though frame 127:202365 has none (privacy: it is seen on every screen and stops it).
- 005/007: the salon code link is in Beauty builds only (DEV builds are); an unlinked specialist joins a salon with it.
- 053 (127:203412): stages and chat rows show when the order has them; the problem row is absent (server takes it on active orders only).
- 127:203734: code page «Подтвердить» at the foot, no edit link (#1621).
- 050 (127:203207): the notice says to keep the screen open, not «в фоне»: there is no background upload. The tile cross and the count line are removed.
- 051: «Повторить»/«Убрать» stay and nothing promises a later send: there is no offline upload queue.
- 050/051 captured: run 53299694234. and 051 after this change; 014 (new assignment on «Сегодня»); 013.

## Beauty V3.1 port (2027-01-02)
Section 11 (127:204092), ported in parallel with Home Services. DEV only. Kept deviations:
- The tab bar and shell are still V2 («Главная», «Календарь»): follow-up.
- «Отказаться» stays on an accepted visit (167:292881 draws no button): the only way to hand it back.
- The moved-visit note does not say who moved it: the feed does not carry it.
- Extra lines kept: promo discount, unverified contact, visit date when not today, restricted account, empty states.
- Calendar: week arrows past the day strip; all seven weekdays; break shown as a range; unpublished reviews marked.
- Income names the month it sums; sign out stays in Settings (no Beauty settings frame).
