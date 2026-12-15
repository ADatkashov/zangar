# ZANGAR Business — implementation matrix

Last updated: 2026-12-12. Audited against `origin/main` `9a3c3c8` (Home Services API 1.26.0, 164 operations) and rebased onto
`f81a921` before opening the PR; no Business app, `packages/**` or API changes landed on main in between.
Next batch (branch `business-next-batch`, still on API 1.26.0, no backend changes): refs 37, 39, 44 and 64 implemented as
UI-only/read-only slices described in their rows; everything else BLOCKED stays BLOCKED.
Specialist-schedule batch (branch `feat/business-specialist-schedule`, combined API 1.42.0, 216 operations, Flyway V30):
B10 closed for the weekly grid (refs 51, 65) — `GET/PUT /partner/specialists/{id}/schedule`; personal hours gate
assignment only (`409 specialist_not_available`); the slot-availability follow-up (API 1.43.0, V31) additionally
marks grid slots without any available specialist unavailable and refuses such bookings/reschedules
(`409 no_specialist_available`). Date exceptions deferred (no
reference screen shows an exceptions editor).
Service-stats batch (branch `feat/business-service-stats`, combined API 1.38.0, 214 operations, no migration): B8
half-closed — real booking counters per service (views/conversion/revenue deliberately absent, never tracked).
Stats batch (branch `feat/business-specialist-stats`, API 1.37.0, 212 operations, no migration): B11 closed for the
employee profile (server-computed completed/active/published-review aggregates).
Profile-edit batch (branch `feat/business-profile-edit`, API 1.36.0, 211 operations, Flyway V26): B14 closed — partner
profile columns + `GET/PUT /partner/profile` (mirrored onto the ACTIVE onboarding application), hub edit screen.
Specialist-fields batch (branch `feat/business-specialist-fields`, combined API 1.39.0, Flyway V28): B9 phone +
specialty/experience exposure (role/invite remain open decisions).
Gallery batch (branch `feat/business-gallery-read`, combined API 1.35.0, 209 operations after #246/#249/#251/#255, no migration): B7 closed — partner
gallery read side (`GET /partner/services/{id}/gallery`), soft-hide delete, and `ServiceView.imageUrl` cover on
partner/consumer service views (see rows 33/37/40/46).
Partner-contracts batch (branch `feat/business-partner-contracts`, Home Services API 1.30.0, 197 operations, no migration):
B4 partner timeline, B5 cancelled-by (reason stays consumer-only), B6 partner disputes list and B12 price snapshot landed
end-to-end (backend + Flutter + tests); see rows 11/14/16/24/29/30/31 and the blocker table. Not yet deployed to DEV.
Full-plan batch (branch `business-mvp-full`, base `main` `baddaf6`, Home Services API 1.27.0, still no backend changes):
the 5-tab shell now reads Главная/Заказы/Услуги/Команда/Профиль (task §7, resolving D4), the dashboard gained the greeting,
quick-action tiles and today/assignment/attention metrics (refs 11/14), the orders list gained status filter chips with
counts and search (ref 16), a reviews screen aggregates the existing per-order review reads (ref 55), and queue/overview/
reviews show the offline state on connection failures (plan state 70). The 72-plan reconciliation lives in
`design/business/IMPLEMENTATION_STATUS.md`.
Lane: this document and `apps/zangar_business/**` only. `apps/zangar_client/**`, `packages/**`, `services/**`,
`.github/**` and `scripts/dev-login-capture.py` belong to other lanes and are not touched.

Sources: the owner's actual Business reference set in `design/home-services/business/`
(69 JPEG files received 2026-12-12; the folder README maps 68 of them — see the discrepancy section),
code inventory of `apps/zangar_business/lib`, `apps/zangar_business/test`, `packages/zangar_design`
(read-only), `services/home-services/api/openapi.yaml` (read-only), and CI/DEV evidence recorded in
`NEXT_TASK.md`.

Statuses (same vocabulary as `docs/client/CLIENT_IMPLEMENTATION_MATRIX.md`):
`NOT_STARTED` → `IN_PROGRESS` → `UI_IMPLEMENTED` → `BACKEND_INTEGRATED` → `TESTED` → `MOCK_INTEGRATED` →
`VERIFIED` → `BLOCKED`.

Honesty rules applied here:
- **No DEV capture was made for this audit.** The parent session holds the DEV emulator/OTP slot, and this lane is
  forbidden to dispatch `dev-app-login-capture.yml`. Therefore nothing in this matrix is `VERIFIED`; the highest
  status below is `BACKEND_INTEGRATED` or `UI_IMPLEMENTED`, supported by code and local widget tests only.
- Widget tests are **not** device evidence. A screen implemented in this branch is `UI_IMPLEMENTED` /
  `BACKEND_INTEGRATED` (with the local test name listed), never `TESTED`/`VERIFIED`.
- Where the owner reference needs data the partner contract does not expose, the row is `BLOCKED` with the exact
  contract that would be needed — not a fake screen and not a guessed work item.
- Where two reference files show the same screen (dashboard variants A/B/C), the first variant is the target and the
  duplicates are recorded as variants, not separate work items.

## Summary

| Status | Count | Which references |
|---|---|---|
| BACKEND_INTEGRATED | 41 | 02-10, 15, 16, 17, 18, 21, 22, 23, 24-27, 29-31, 33, 37, 39-43, 45, 46, 47, 48, 49, 51, 52, 53, 63, 65, 68 |
| UI_IMPLEMENTED | 17 | 01, 11, 14, 19, 32, 34-36, 38, 44, 50, 54-56, 64, 66, 67 |
| NOT_STARTED | 0 | — |
| BLOCKED | 0 | — |
| IN_PROGRESS | 0 | — |
| Not a Business screen / duplicate variant / presentation graphic / role decision | 10 | 12, 13, 20, 28, 57-62 |
| **Total reference files mapped** | **68** |

Counts are per reference file, not per logical screen: several references are steps of one flow (the service
wizard, refs 34-39) and several are duplicates (dashboard variants, refs 11-13). Rows marked "needs owner
clarification" are not counted as work in the queue.

## Auth and onboarding (refs 01-10)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 01 | `11.19.30.jpeg` | Splash (dark, briefcase) | `shell/splash.dart` (restoring-session spinner, brand mark, wordmark) | n/a | DESIGN_LOCAL_VERIFIED (headless harness, see design/verification/business/MATRIX.md) | `shell_test`, `welcome_test` | Clover mark, wave bands, violet briefcase and gradient rebuilt to ref 01; pager dots omitted (no real carousel); not device-verified. |
| 02 | `11.19.30 (1).jpeg` | Business sign-in (phone + Passkey) | `ui/sign_in_screen.dart`: native phone entry via `zangar_phone_signin`, browser fallback | Keycloak Business client, phone OTP, PKCE | BACKEND_INTEGRATED | `onboarding_sign_in_test` | Native form has no Passkey button (SDK has no passkey API); Passkey works inside the browser fallback. Country prefix selector added. |
| 03 | `11.19.30 (2).jpeg` | Confirm number (4 boxes in mock) | Same screen, server-driven code cells | Keycloak OTP (6 digits on DEV), resend/expiry/attempt limits | BACKEND_INTEGRATED | `onboarding_sign_in_test` | Four boxes are a visual mock only (AGENTS.md rule); the app renders the server challenge length. |
| 04 | `11.19.31.jpeg` | Representative registration | `onboarding/onboarding_flow.dart` representative step | `GET/PUT /business-onboarding/representative` | BACKEND_INTEGRATED | `onboarding_flow_test`; DEV captures of screens 2-8 (NEXT_TASK) | Consent is a synthetic DEV fixture; real legal texts are owner-supplied config. |
| 05 | `11.19.31 (1).jpeg` | Company registration (ТОО/ИП, БИН) | company step | `PUT /business-onboarding/company`, identifier claim | BACKEND_INTEGRATED | `onboarding_flow_test` | Same. |
| 06 | `11.19.31 (2).jpeg` | Company information (logo, contacts, address) | profile step + logo upload | `PUT /business-onboarding/profile`, `PUT/DELETE /logo`, presigned read URL | BACKEND_INTEGRATED | `onboarding_flow_test` | Same. |
| 07 | `11.19.31 (3).jpeg` | Data verification summary | review step | application view | BACKEND_INTEGRATED | `onboarding_flow_test` | Same. |
| 08 | `11.19.31 (4).jpeg` | Application submitted (status timeline) | pending step | `POST /submit`, application status | BACKEND_INTEGRATED | `onboarding_flow_test` | Control moderation timeline is a Control screen, not Business. |
| 09 | `11.19.32.jpeg` | Application rejected (correction list) | rejected step, returns to the saved draft | `POST /edit`, corrections list | BACKEND_INTEGRATED | `onboarding_flow_test` | Correction stages map to the application fields. |
| 10 | `11.19.32 (1).jpeg` | Company connected (success) | active step | `ACTIVE` application + partner | BACKEND_INTEGRATED | `onboarding_flow_test`; DEV activation run recorded in NEXT_TASK | The success screen leads into the cabinet. |

## Home and dashboard (refs 11-15)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 11 | `11.19.32 (2).jpeg` | Home dashboard — variant A (first) | `ui/overview_screen.dart` + `ui/home_shell.dart` | `GET /partner/booking-requests`, `/partner/services`, `/partner/specialists`, `GET /partner/finance/summary` (API 1.44.0), `GET /partner/profile` | UI_IMPLEMENTED | `ui_test` overview test; `mvp_batch_test` (ref-11 hero, quick actions, KPI tiles) | Rebuilt to the reference (2026-12-14): violet hero (white sparkle + BUSINESS pill, bell with unread dot, avatar), «Добро пожаловать!», company row (trade/legal name from the partner profile, «Активна» pill when ACTIVE), 4 quick-action tiles (add service / work schedule / specialists / analytics->today summary), «Обзор за сегодня» KPI tiles (new=pending, in-work=open not pending, waiting=confirmed without specialist, revenue=today's payable-clawback from the settlement ledger via `/partner/finance/summary` — real sums, `—` when the endpoint is unavailable), dismissible promo banner, latest-orders card (order number, service, time, status badge). Bottom tabs stay Главная/Заказы/Услуги/Команда/Профиль: ref 11's fifth tab reads «Ещё», but ref 64 (later file, 11.19.45) shows Профиль selected and D4 already resolved Профиль — recorded deviation, the selected-tab violet pill matches both. Functionally DEV-verified captures exist for the PREVIOUS layout (runs 49009115434/49012150430, EN); DESIGN_VERIFIED is **not** claimed for the rebuilt hero until a fresh emulator capture is compared side-by-side with this reference. Fixture partners created without an application have no trade name (hero falls back to the app name) until the profile backfill (`coalesce(p.name)`) lands. Owner acceptance pending. |
| 12 | `11.19.32 (3).jpeg` | Home dashboard — variant B | same screen | same | — | — | Duplicate/variant of ref 11; not a separate work item. Differences: order card composition and KPI order. |
| 13 | `11.19.33.jpeg` | Home dashboard — variant C | same screen | same | — | — | Duplicate/variant of ref 11. |
| 14 | `11.19.33 (1).jpeg` | Today summary (KPIs, needs attention) | `ui/today_screen.dart` | partner lists + `GET /partner/finance/summary` (API 1.44.0) | UI_IMPLEMENTED | `business_screens_test` today cases (incl. 320dp/200%) | Rebuilt to the reference (2026-12-14): violet header (back, centered title+date, calendar -> partner schedule), orders-today card with briefcase medallion and a real delta-vs-yesterday pill (slot dates in the same list), four pastel state tiles in one row, «Ключевые показатели» (ledger revenue, average check = revenue/completed-today, completion rate; em dash when finance is unavailable), one attention card with tinted icon medallions and waited-minutes from the server decision deadline. Earlier DEV captures (KK 49130687936, RU 49134671339) show the PREVIOUS layout on an empty day; DESIGN_VERIFIED for the rebuild is pending a healthy capture run (GH emulator GPU degraded since 2026-12-13 20:15 UTC; local harness comparison done instead). |
| 15 | `11.19.33 (2).jpeg` | Notifications | Business-local `ui/notifications_screen.dart` (2026-12-15; the shared `NotificationsView` stays for Pro): violet header with mark-all-read action and filter pills in the header bottom, Сегодня/Вчера/дата sections, kind-tinted cards with medallions, HH:mm + unread dots, tap opens the related order | `GET /partner/notifications`, `POST /partner/notifications/read` | BACKEND_INTEGRATED | `ui_test` notifications test (titles, mark-read autoget, honest empty Компания tab); local captures `design/verification/business/ref15_before_cmp.jpg` + `ref15_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds) | Titles are composed from the feed action (no order number in `NotificationFeed` — the mock's «№HS-…» cannot be shown); Компания/Система pills are honest empty tabs (the partner feed carries only booking events — no company/payment/app-update source). |

## Orders lifecycle (refs 16-32)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 16 | `11.19.33 (3).jpeg` | Orders list | `ui/queue_screen.dart` | `GET /partner/booking-requests` | BACKEND_INTEGRATED | `ui_test` queue cases + 320dp/200% loop; `mvp_batch_test` filters/search/offline; DEV tour capture run 49021967250 light+dark at `artifacts/screenshots/home-services/business/{light,dark}/16-orders.png` | Full-plan batch: status filter chips (Все/Новые/Активные/Завершённые/Отменённые) with counts from the fetched partner list, search by number/service/address/specialist, a distinct no-filter-results state, and the offline state on connection failures. Open orders first, then by time. `orderNumber`, `urgent`, `materialsNeeded` are parsed and shown; the price snapshot line renders on DEV (`from 8500 ₸`). No server-side search endpoint exists; filtering is over the already-fetched partner list. Visual delta vs ref (minor): capture locale is EN (emulator default), chip row scrolls horizontally. |
| 17 | `11.19.33 (4).jpeg` | New order incoming (accept/decline, timer) | `ui/incoming_order_screen.dart` (ref-17 composition: bolt header, countdown chip, number/price, address, slot, masked customer + call, comment, Decline/Accept, assign-later note), opened by tapping a pending queue card; its map button leads to the order detail | `PartnerBookingRequest.decisionDeadline` (API 1.43.0), masked `customerName` + call-through (API 1.45.0) | BACKEND_INTEGRATED | `mvp_batch_test` ref-17 case (composition + server confirm); countdown/category cases | B1+B2 contracts landed earlier (#339/#348); this batch adds the dedicated screen. No DEV frame: the fixture set holds no pending order for the fixture partner (fixtures confirm theirs), so device evidence is the widget test over the real API shapes. Visual rebuild (2026-12-15): single ref card with orange bolt header, mm:ss deadline chip, grouped price (`priceText` now groups like `formatPrice`), desired-time range from `slotMinutes` (shared `formatSlotRange`), comment bubble and in-card actions; local capture `design/verification/business/ref17_cmp.jpg` (DESIGN_IN_PROGRESS). Category prefix remains absent (no category field on the partner order view). |
| 18 | `11.19.34.jpeg` | Order detail (incoming) | `ui/order_screen.dart` with a KUNDE Maps order-location section (kunde batch) | partner order view (+`latitude`/`longitude`, combined API 1.40.0) | BACKEND_INTEGRATED | `ui_test` detail cases; `mvp_batch_test` map-builder cases; `PartnerContractsApiTest` coords assertion; DEV tour capture run 49111976171 at `artifacts/screenshots/home-services/business/light/29-order-history.png` | Reference shows customer name, call button and map preview; consumer identity stays excluded by design, but the stored customer point is now exposed to the partner (same address they already see as text) and rendered with `kunde_maps_sdk` 0.3.0 (`KundeMapView`, injectable builder seam per ADR-010). On the capture the map widget and destination marker render with attribution; PMTiles graphics stay blank in the CI emulator (GL/tile fetch), so tile painting is not claimed from this capture. Rebuilt to ref 18 in #373 (`5926cca`): violet header with a 4-step lifecycle stepper timed from server events, facts card, customer-comment card and an executor card with published rating/completed stats; local emulator harness screenshot with fake data only — DESIGN_VERIFIED pending a healthy GH capture run. Visual batch (2026-12-15): date/time now renders the slot range from `slotMinutes`, executor heading is «Исполнитель», assign/replace moved out of the executor card, rating line carries the pluralized completed count; local capture `design/verification/business/ref23_cmp.jpg` (DESIGN_IN_PROGRESS). Recorded deviations: no category title (no field), summary badge is the server status not the stepper word, no message buttons (no partner chat contract, W6), executor initials (no photo field), and no «Завершить заказ» action (D6: Business does not complete orders). |
| 19 | `11.19.34 (1).jpeg` | Accept order confirmation | `confirmOrderAction` ref-19 bottom sheet (2026-12-15: violet emblem, deadline+cost tile; the detail button opens it before acting) | `POST /partner/booking-requests/{id}/confirm` | UI_IMPLEMENTED | `ui_test` decline/cancel dialog test | Confirm has a dialog; decline does too, but without reasons (ref 23). |
| 20 | `11.19.34 (2).jpeg` | Order accepted (diptych export) | — | — | — | — | Presentation export graphic, not an app screen. Needs owner clarification whether it is a shareable image feature. |
| 21 | `11.19.34 (3).jpeg` | Assign master | `ui/specialist_picker.dart` full-screen flow (2026-12-15, was a bottom sheet): violet header + order card, name search, Все/Свободны/Заняты pills with counts, candidate cards (initials avatar, server rating + completed count, availability line incl. busy-until from overlapping bookings, right radio, first free preselected), pinned actions | `GET /partner/specialists`, per-specialist `GET .../stats` + `/schedule`, `GET /partner/booking-requests` for overlap, `POST .../assign` | BACKEND_INTEGRATED | `ui_test` assign/busy cases (preselection + causal call assertions); local captures `design/verification/business/ref21_before_cmp.jpg` + `ref21_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds) | Unlinked specialists are visibly marked («Аккаунт не привязан») and remain assignable (the server accepts them; they just cannot see Pro until linked). Busy = off-shift, outside personal hours, or an overlapping live booking (busy-until computed from real orders). No category line on the order card (no such field). |
| 22 | `11.19.34 (4).jpeg` | Replace master | same picker from the detail screen; replace mode adds the «Текущий мастер» card (rating, in-work line, Заменить selects the first free candidate), «Выберите нового мастера» heading and the Pro-notification plaque | same | BACKEND_INTEGRATED | `ui_test` replace case | Current-master card and plaque implemented; candidate selection/availability identical to ref 21. |
| 23 | `11.19.35.jpeg` | Decline order (reasons) | `ui/decline_screen.dart` full-screen flow (rebuilt to the JPEG 2026-12-15; was a dialog): reason cards with right radios, comment required for `other` (200-char counter + inline error), from queue, incoming and order detail | `POST .../decline {reason?, comment?}` (API 1.32.0, optional body) | BACKEND_INTEGRATED | `ui_test` decline-reason flow (incl. mandatory-comment block) + 320dp/200% RU/KK light/dark overflow case; `orders_api_test` taxonomy body; backend `BookingApiTest.declineWithReasonIsVisibleToConsumerAndControl`; local captures `design/verification/business/ref23_before_cmp.jpg` + `ref23_cmp.jpg` (DESIGN_IN_PROGRESS, 3 compare rounds) | Reason stored on the decline audit event and visible to the consumer (order history detail) and Control; no body = plain decline (backward compatible). Deviations vs the mock: no category line (no category field on `PartnerBookingView`), header «⋯» absent (shared chrome). Note: the brief named `11.19.35 (1).jpeg` — that file is actually ref 24 «Выполнение заказа»; the decline PNG implemented is `11.19.35.jpeg` per the folder README map. |
| 24 | `11.19.35 (1).jpeg` | Order execution progress | status badge + specialist block, plus the history timeline (`ui/order_history_screen.dart`) and the ref-24 header title «Выполнение заказа» with order-number subtitle for in-execution statuses (2026-12-15) | `GET /partner/booking-requests/{id}/events` (API 1.30.0); Pro drives transitions | BACKEND_INTEGRATED | `ui_test` status cases; `mvp_batch_test` history case; `PartnerContractsApiTest` | Timeline lists actions with actor roles; no graphical stage stepper (the server events are the source, not a client-side stage model). |
| 25 | `11.19.35 (2).jpeg` | Estimate for order (approval status) | `ui/estimate_detail_screen.dart` full screen (2026-12-15) opened from the read-only `ui/estimates_section.dart` cards; grouped work/material lines, grand total, approval stepper, refresh + estimate-history dialog | `GET /partner/booking-requests/{id}/estimates` (incl. lines `kind/title/qty/unit/unitPrice/lineTotal`, `createdAt/decidedAt`) + events for the history dialog | BACKEND_INTEGRATED | `ui_test` estimate test; local capture `design/verification/business/ref25_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds) | «Изменить смету» omitted — no partner estimate-edit endpoint exists (the specialist proposes, the customer decides). |
| 26 | `11.19.35 (3).jpeg` | Reschedule date/time (business-initiated) | `ui/reschedule_screen.dart` full-screen flow (2026-12-15, was a bottom sheet): violet header + order card with labeled current slot, «Новая дата» row (system picker over the 14-day horizon) and «Новое время» row (server slot grid, first available slot preselected), notification plaque, pinned actions | `GET /services/{id}/slots`, `POST .../reschedule` | BACKEND_INTEGRATED | `ui_test` reschedule test (time-row expands the grid); local captures `design/verification/business/ref26_before_cmp.jpg` + `ref26_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds) | Named deviations: the mock's reason cards are omitted — the reschedule contract accepts only a slot, so a reason selection would be a fake control; the plaque drops the mock's «клиент должен подтвердить» clause (partner reschedule moves the slot immediately server-side; the customer is notified via the timeline) and the submit label stays truthful («Перенести заказ»). |
| 27 | `11.19.35 (4).jpeg` | Photo report (before/after) | shared `EvidencePhotos` in the detail screen | `GET .../photos`, `GET .../photos/{id}/view` | BACKEND_INTEGRATED | `ui_test` evidence test | Kinds before/after/evidence are labelled; the reference's full-screen gallery is the shared viewer. |
| 28 | `11.19.36.jpeg` | Complete order (checklist) | — | Pro completes, Client confirms | BLOCKED | — | Business completion authority is undecided (D6). |
| 29 | `11.19.36 (1).jpeg` | Order history (chronology) | `ui/order_history_screen.dart` full screen opened from the `ui/history_section.dart` header | `GET /partner/booking-requests/{id}/events` → `[{action, fromStatus, toStatus, actorRole, at}]`, tenant-scoped, no subjects/details | BACKEND_INTEGRATED | `PartnerContractsApiTest` (scoped, 404 cross-tenant, no subject/detail); `mvp_batch_test` history case; DEV tour capture run 49021967250 at `artifacts/screenshots/home-services/business/light/29-order-history.png` | B4 closed as proposed, minus free-text detail (never leaves the service). Visual rebuild (2026-12-15): full-screen `ui/order_history_screen.dart` opened from the history section header — violet header + order card, vertical chronology with lifecycle titles (Создан/Принят компанией/Назначен мастер/Согласована смета/Выполнение работ/Завершён), actor-role subtitles, today/yesterday times, green final node, and navigation rows into the photo report, the estimate, reschedule changes and comments; local capture `design/verification/business/ref29_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds). Subtitle sentences from the mock remain absent (event details/subjects never leave the service, B4). |
| 30 | `11.19.36 (2).jpeg` | Cancelled order (reason, initiator) | dedicated ref-30 cancelled card on the order detail (2026-12-15): structured reason category, initiator role, cancellation time from the server timeline when present; queue card keeps the `cancelledBy` line | `PartnerBookingView.cancelledBy` (actor role of the cancel event, API 1.30.0) | BACKEND_INTEGRATED | `PartnerContractsApiTest` (business- and consumer-cancelled; reason text absent from partner payload) | B5 half-closed deliberately: the initiator is exposed, the consumer's free-text reason is **not** — the existing server privacy rule shows it only to the consumer. Showing it to the partner needs an explicit owner privacy decision (see blocker table). |
| 31 | `11.19.36 (3).jpeg` | Disputes list | `ui/disputes_screen.dart` (profile entry, status filter chips) | `GET /partner/disputes?status=` (API 1.30.0), newest first, tenant-scoped | BACKEND_INTEGRATED | `PartnerContractsApiTest` (scoped/filter/400); `mvp_batch_test` disputes cases; DEV tour capture run 49021967250 at `artifacts/screenshots/home-services/business/light/31-disputes.png` | B6 closed for the list; counts are derived from the returned list per filter (no separate counts field). Tap opens the order (existing per-order dispute section). Visual delta (minor): status chips scroll horizontally in EN (short status labels since the ref-31 rebuild). Visual rebuild (2026-12-15): subtitle header, search pill over the fetched list, count-badge chips (counts from one unfiltered read, best-effort), status-medallion cards with «Сегодня/Вчера» dates (`formatDayTime`); local capture `design/verification/business/ref31_cmp.jpg` (DESIGN_IN_PROGRESS). No DSP number/customer name is shown — the partner contract carries neither. |
| 32 | `11.19.36 (4).jpeg` | Dispute detail (positions of parties) | `ui/dispute_detail_screen.dart` full screen (2026-12-16) opened from the disputes list/feedback section: сущность, позиции сторон from real thread messages, Переписка composer with photo attach (reserve/upload/confirm), Файлы grid, Решение tab; composer freezes once decided | per-order disputes (reason/description/status/resolution); **partner thread API ready (API 1.62.0, V36):** messages + photo trio under `/partner/booking-requests/{id}/disputes/{disputeId}/…` | UI_IMPLEMENTED | `ui_test` feedback test; backend `OrdersApiTest.partnerDisputeThreadPostReadScopeAndPhotos` | Backend thread closed (B6) and client screen shipped (2026-12-16): tabs Детали/Переписка/Файлы/Решение, party positions, composer while open, frozen when decided. No dispute number is fabricated (no such backend field — title comes from the order number, per the W6 spec). |

## Services (refs 33-46)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 33 | `11.19.36 (5).jpeg` | My services list | `ui/services_screen.dart` (cover image on the card since the gallery batch) | `GET /partner/services` (`Service.imageUrl`, combined API 1.35.0) | BACKEND_INTEGRATED | `services_test`; DEV tour capture run 49031954644 at `artifacts/screenshots/home-services/business/light/33-services.png` | Cover is the first available gallery image (else the legacy cover), short-lived URL, null without storage — the fixture services carry no gallery rows, so the capture honestly shows no covers. No category grouping in this list (categories browser is ref 45). |
| 34 | `11.19.37.jpeg` | Add service — step 1: category | `ServiceFormScreen` category dropdown; new categories browser (ref 45) | `GET /partner/categories` | UI_IMPLEMENTED | `services_test` category test; `business_screens_test` categories | Single-form flow, not the 5-step wizard. Category icons are generic. |
| 35 | `11.19.37 (1).jpeg` | Add service — step 2: main info | same form | `POST /partner/services` | UI_IMPLEMENTED | `services_test` create test | Wizard steps are collapsed into one form. |
| 36 | `11.19.37 (2).jpeg` | Add service — step 3: price & options | same form (price, included, hours, slot, master name) | same | UI_IMPLEMENTED | `services_test` | "Тип услуги" (at home / in salon) has no backend field. |
| 37 | `11.19.37 (3).jpeg` | Add service — step 4: photos | `ui/service_photos.dart` section in the edit form of an existing service: existing gallery loads with thumbnails and soft-hide delete (confirmation dialog), session picks upload as before; a just-uploaded photo is deduped against the server rows by revision | `POST .../gallery` reserve + presigned PUT + `POST .../gallery/confirm`; **read side closed (combined API 1.35.0):** `GET /partner/services/{id}/gallery` (all rows incl. hidden, short-lived URLs) + `DELETE .../gallery/{imageId}` (soft-hide, idempotent); `Service.imageUrl` cover | BACKEND_INTEGRATED | `services_test` photos cases incl. existing-gallery load/delete-after-confirm; `ServiceDetailsApiTest.partnerGalleryReadSideListsCoverAndHidesImages`; DEV tour capture run 49031954644 at `artifacts/screenshots/home-services/business/light/37-service-photos.png` | A service id exists only after creation, so wizard step-4 ordering is still not implemented; hidden rows stay hidden in the UI (no unhide/restore endpoint — re-upload to bring a photo back). The captured fixture service has no gallery rows, so tiles/delete are proven by API+widget tests, not by the capture. |
| 38 | `11.19.37 (4).jpeg` | Add service — step 5: review & publish | form save | `POST /partner/services` | UI_IMPLEMENTED | `services_test` | No separate review step; the form is the review. |
| 39 | `11.19.38.jpeg` | Service published (success) | `ServicePublishedScreen` pushed by the services list and the category list after `POST /partner/services` returns the created row; rebuilt to the reference (2026-12-15): painted check-badge illustration, named success subtitle, cover/category/duration/price card, «Просмотреть услугу» (ref 40) / «Добавить ещё услугу» (wizard) / «Вернуться в мои услуги» | server-created `Service` (title/price/active/category/duration) + `GET /partner/categories` for the category name | BACKEND_INTEGRATED | `services_test` create case; `business_screens_test` categories case; local capture `design/verification/business/ref39_cmp.jpg` (DESIGN_IN_PROGRESS) | Price renders without the «от» prefix (the partner model carries no priceType — recorded). No DEV capture. |
| 40 | `11.19.38 (1).jpeg` | Service details | new `ui/service_details_screen.dart` (2026-12-15), opened from the published screen and from list cards; edit pencils/buttons push the existing edit form, deactivate keeps the shared confirmation sheet | partner service view + `GET /partner/categories` + `GET /partner/services/{id}/gallery` + `POST .../activate\|deactivate` | BACKEND_INTEGRATED | `services_test` details case (hero toggle through the confirmation sheet); local capture `design/verification/business/ref40_cmp.jpg` (DESIGN_IN_PROGRESS) | «Тип услуги» row omitted (no backend field); gallery thumbs come from the real gallery endpoint (empty fixture shows only the add tile, which opens the editor). |
| 41 | `11.19.38 (2).jpeg` | Service statistics | statistics card in the edit form (`_serviceStatsCard`, stats batch); ref-41 views/chart/revenue page has no API and is not invented (2026-12-15) | `GET /partner/services/{id}/stats` (combined API 1.38.0): `{ordersTotal, completedOrders, activeOrders, cancelledOrders, declinedOrders}` from stored bookings | BACKEND_INTEGRATED | `PartnerContractsApiTest.serviceStatsCountStoredBookingsByStatus`; `services_test` counters + retry cases; DEV tour capture run 49096581136 at `artifacts/screenshots/home-services/business/light/37-service-photos.png` (real counters 8/4/2/1/1 above the photos section) | B8 half-closed by design: views/conversion/revenue are deliberately absent — the service records no view events and no price-of-completed-orders aggregate may be invented; only real booking counters are shown. Deployed (run 49096227556, live 214 ops). |
| 42 | `11.19.38 (3).jpeg` | Edit service | `ServiceFormScreen(existing:)`; appbar title now «Редактирование услуги» (2026-12-15) | `PUT /partner/services/{id}` | BACKEND_INTEGRATED | `services_test` update test; local baseline capture `design/verification/business/ref42_cmp.jpg` | Hours are locked while future requests hold slots (server `409 schedule_locked`), explained in the form. Restructured to ref 42 (2026-12-15): photos section first, then title → category (layers icon) → description → side-by-side cost + duration («до 1 часа» labels), master/included/work-hours below, «Сохранить изменения» bar; local capture `design/verification/business/ref42_cmp.jpg` (DESIGN_IN_PROGRESS). Remaining deltas: the photos section's internal tile grid/«Главное» badge (shared with wizard step 4; no cover flag server-side) and «Тип услуги» (no backend field) are recorded, not faked. |
| 43 | `11.19.39.jpeg` | Service status (activate/deactivate) | status badge + toggle on card and form | `POST /partner/services/{id}/activate|deactivate` | BACKEND_INTEGRATED | `services_test` visibility test | — |
| 44 | `11.19.39 (1).jpeg` | Deactivate service confirmation | `_DeactivateServiceSheet` (pause icon, reference copy, confirm/cancel) opened from the service card and the edit-form toggle before any API call | `POST /partner/services/{id}/deactivate` (unchanged) | UI_IMPLEMENTED | `services_test` visibility and form-toggle cases (cancel sends nothing, confirm calls the API) | Reactivation stays one tap (no sheet); deactivation remains reversible from the card/form. No DEV capture. |
| 45 | `11.19.39 (2).jpeg` | Categories list | `ui/service_categories_screen.dart` (this branch) | `GET /partner/categories` + `GET /partner/services` (counts client-side) | BACKEND_INTEGRATED | `business_screens_test` categories; local capture `design/verification/business/ref45_cmp.jpg` (DESIGN_IN_PROGRESS) | Search and counts are real and the layout matches the mock; category icons are generic (no icon in the contract). |
| 46 | `11.19.39 (3).jpeg` | Services in category | `ui/service_categories_screen.dart` category detail (this branch) | same; "add service" prefills the category | BACKEND_INTEGRATED | `business_screens_test` category detail | No service photos (B7), no per-card menu; tap opens the edit form. |

## Team (refs 47-56, 65-68)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 47 | `11.19.39 (4).jpeg` | Team (employees list) | `ui/team_screen.dart` | `GET /partner/specialists` | BACKEND_INTEGRATED | `ui_test` team test | Card now opens the employee profile (ref 49); the edit sheet moved behind it. |
| 48 | `11.19.40.jpeg` | Add employee | `SpecialistFormScreen` full-screen flow (2026-12-15; was a bottom sheet): «Основная информация» card (ФИО with example hint, phone, specialty, experience), Pro-connection toggle card wired to the real add-vs-invite paths | `POST /partner/specialists` (optional profile fields, combined API 1.39.0) / `POST /partner/specialists/invite` (B13) | BACKEND_INTEGRATED | `ui_test` add test; `PartnerContractsApiTest.partnerSpecialistProfileFieldsRoundTripAndStayScoped`; local captures `design/verification/business/ref48_before_cmp.jpg` + `ref48_cmp.jpg` (DESIGN_IN_PROGRESS, 2 rounds) | Named deviations: photo block omitted (no photo field/API), role tiles omitted (single «Мастер» role in MVP — role semantics are a product decision), specialty is a text field (no specialization catalog API), phone has no country selector (stored as full international number). |
| 49 | `11.19.40 (1).jpeg` | Employee profile | `ui/employee_screen.dart` + statistics card (stats batch) | `GET/PUT /partner/specialists/{id}`, `GET /partner/booking-requests`, `GET /partner/specialists/{id}/stats` (combined API 1.37.0), specialist/partner schedules (B10) | BACKEND_INTEGRATED | `business_screens_test` employee cases; `mvp_batch_test` stats cases; DEV tour capture run 49092626252 at `artifacts/screenshots/home-services/business/light/49-employee.png` (real DEV values: 9 completed / 3 active / 0 published / —) | Real: name, linked/unlinked, active, on/off shift, phone/specialization/experience when filled, orders, edit, deactivate/activate, and server statistics. Still missing from the reference: on-time percent (role/invite shipped as B13 #353; the individual schedule editor is on this screen, B10 batch). Top rebuilt to the reference (2026-12-14): violet header (sparkle+wordmark, back, centered title, overflow edit menu), identity card with two-initials avatar (no photo API — the reference photo/camera badge are not faked), and the Pro-link card with the mint «Подключён» pill; editing remains the existing form sheet (the reference's own form fields for employment type/график-режим have no backend contract and were not invented). Older DEV capture shows the previous layout; DESIGN_VERIFIED pending a healthy capture run. Visual batch (2026-12-15, incl. #407 fix-forward): contact chips inside the identity card, separate nav cards, 3-tile statistics card (completed / average rating / on-time `—` — no server definition, B11), «График работы» card with the effective-schedule subtitle, mint activity pill (off-shift honestly reads «Не на смене»); local capture `design/verification/business/ref49_cmp.jpg` (DESIGN_IN_PROGRESS). |
| 50 | `11.19.40 (2).jpeg` | Edit employee profile | `SpecialistFormScreen` full-screen flow opened from the employee profile (2026-12-15): identity header card (initials, specialty, mint activity pill), «Основная информация» card, effective-schedule row into the schedule editor, Pro-link status card, shift/employment switches | `PUT /partner/specialists/{id}` (optional profile fields; null leaves the stored value unchanged) + schedule read | UI_IMPLEMENTED | `ui_test` team test; `business_screens_test` profile-fields case; local capture `design/verification/business/ref50_cmp.jpg` (DESIGN_IN_PROGRESS) | Name, phone, specialization (current language), experience, shift and employment; the server refuses deactivation with live jobs (`409 has_live_jobs`). Deviations: no photo/camera badge (no photo API), no employment-type or schedule-mode dropdowns (no such backend fields — the schedule row opens the real editor). |
| 51 | `11.19.40 (3).jpeg` | Employee work schedule (weekly) | `ui/specialist_schedule_screen.dart` from the employee profile (B10 batch) | `GET/PUT /partner/specialists/{id}/schedule` (combined API 1.42.0, Flyway V30 `specialist_schedule`); empty days = no personal restriction | BACKEND_INTEGRATED | `PartnerContractsApiTest.specialistScheduleGatesAssignmentButNotTheSlotGrid`; `mvp_batch_test` schedule case (editor save; picker marks outside-hours specialists) | Semantics (implemented B10 decision, owner-confirmed 2026-12-13): personal hours narrow **assignment** (`409 specialist_not_available`, picker greys the candidate with «Не работает в это время»); since API 1.43.0 the consumer slot grid is also availability-aware — a slot with no active on-shift specialist covering it (and free then) renders `available=false` and create/reschedule refuse it (`409 no_specialist_available`). No date exceptions (no reference screen for them; the ref-51 exceptions tab now renders an honest unavailable note instead of a fake editor). Deployed (DB run 49125472690, latest-main redeploy 49126067641); DEV tour capture run 49126560137 at `artifacts/screenshots/home-services/business/light/51-employee-schedule.png`; RU run 49128797948 at `ru/51-employee-schedule.png`, KK run 49130687936 at `kk/51-employee-schedule.png`. Visual rebuild (2026-12-15): identity card, segmented week/exceptions bar, single checkbox card with full weekday names and time pills, info banner, «Сохранить график»; local capture `design/verification/business/ref51_cmp.jpg` (DESIGN_IN_PROGRESS). |
| 52 | `11.19.40 (4).jpeg` | Team statistics | `ui/team_stats_screen.dart` from the Team tab, rebuilt to the reference in #398 (`f31fb45`) | `GET /partner/team-stats?from&to` (period pills Сегодня/Неделя/Месяц/Период; completion by slot date, revenue = settlement payable−clawback, rating = published reviews in period, busy = active specialists with a live job now) | BACKEND_INTEGRATED | `mvp_batch_test` team-statistics case; local design capture `design/verification/business/ref52_cmp.jpg` | KPI tiles, painted daily bar chart and workload donut over the aggregate endpoint; `—` when a value is absent. On-time percent remains absent (no server definition exists). |
| 53 | `11.19.41.jpeg` | Employee activity calendar | `ui/employee_activity_screen.dart` from the employee profile; W4 rebuild (2026-12-15): Неделя default, Месяц kept (all `activity-day-*` keys), Список; identity + effective-schedule card (specialist schedule else partner schedule, uniform-range text only), week strip with working-day dots, time-proportional day timeline, summary tiles | `GET /partner/booking-requests` (incl. `slotMinutes` duration snapshot, Flyway V35) filtered by `specialistId`; `GET/PUT /partner/specialists/{id}/schedule` + `GET /partner/schedule` (B10) | BACKEND_INTEGRATED | `mvp_batch_test` activity cases (month grid/day list/empty day/navigation; week timeline blocks 09:00–11:00, free gap ≥15 min, summary orders/free/load, honest `—` without window/duration, list mode); local design capture `design/verification/business/ref53_cmp.jpg` (DESIGN_IN_PROGRESS, not device-verified) | Timeline blocks are start–start+`slotMinutes` from the server snapshot; free/load are `—` without a window or duration, never invented. Recorded deviations vs the mock: no break/lunch block (no backend field — the hour renders as free time), initials avatar (no photo API), and the mock's «Вторник, 16 декабря» weekday is wrong for the real 2026 calendar (16 Dec 2026 is a Wednesday; the real calendar wins). Earlier DEV capture run 49102019336 shows the previous month-only layout. |
| 54 | `11.19.41 (1).jpeg` | Employee orders | `ui/employee_screen.dart` orders screen: identity card, counted filter chips, priced cards with order numbers (local capture 2026-12-15) | `GET /partner/booking-requests` filtered by `specialistId`; `GET /partner/specialists/{id}/stats` for the identity rating | UI_IMPLEMENTED | `business_screens_test` employee orders (tab counts, identity count/rating, priced card) | Rebuilt to the reference in #375 (`7bc246f4`): violet header, identity card (initials avatar — no photo API, name, specialty, Активен pill, real returned-order count + published rating), tab chips with counts, and cards with status pill, order number, real partner-contract price when present (hidden when absent), service icon tile (orders carry no service photos), title/address/slot and chevron. Local harness screenshot (fake data) matched the reference; DESIGN_VERIFIED pending a healthy GH capture run. |
| 55 | `11.19.41 (2).jpeg` | Employee reviews (rating breakdown) | `ui/employee_reviews_screen.dart` from the employee profile; visual pass (2026-12-15): shared BizAppBar header, mint activity pill, date-only review dates; aggregates reviews of the specialist's completed orders from the existing per-order reads, average and count computed only from returned reviews | `GET /partner/booking-requests`, then `GET /partner/booking-requests/{id}/review` per completed order | UI_IMPLEMENTED | `mvp_batch_test` reviews cases (aggregation over completed only, honest empty state, 320dp/200% dark); local captures `design/verification/business/ref55_before_cmp.jpg` + `ref55_cmp.jpg` (DESIGN_IN_PROGRESS) | The partner review carries no customer identity or photos, so cards lead with the service and show no photo row; the «С фото» pill and laurel wreath are absent (no such data/decoration in contract). No DEV capture. |
| 56 | `11.19.41 (3).jpeg` | Employee actions + deactivate sheet | employee profile actions: edit, deactivate/activate bottom sheets with consequence bullets (refs 56/67, 2026-12-15) | `PUT /partner/specialists/{id}` (`active`) | UI_IMPLEMENTED | `business_screens_test` deactivate case | Reference shows extra actions (call, invite, schedule) that have no contract. |
| 65 | `11.19.45 (3).jpeg` | Employee week schedule (calendar grid) | same editor as ref 51 (`ui/specialist_schedule_screen.dart`, weekday rows); week-grid presentation variant recorded | same as ref 51 | BACKEND_INTEGRATED | same B10 tests as ref 51; local comparison `design/verification/business/ref65_cmp.jpg` | The mock's 7-column time grid is an alternative presentation of the same weekly hours/orders; the canonical «Неделя» mode is the ref-53 day timeline (first-variant rule), so the grid variant is recorded in the design matrix, not implemented as an unlabelled fourth mode. |
| 66 | `11.19.46.jpeg` | Pro account linking status | linking card in the employee profile (this branch) | `linked` flag on `Specialist`; refresh reloads the list | UI_IMPLEMENTED | `business_screens_test` linking case | No phone, no Pro account status and no link/unlink action (only Control can link); the three-step explanation is rendered as static guidance. |
| 67 | `11.19.47.jpeg` | Activate employee confirmation | ref-67 activation bottom sheet on the employee profile (named body, bullet note, 2026-12-15) | `PUT /partner/specialists/{id}` | UI_IMPLEMENTED | `business_screens_test` activate case | — |
| 68 | `11.19.47 (1).jpeg` | Invite employee | Team app-bar invite (`SpecialistForm` invite mode) + pending badge + profile resend; Pro waiting state accepts the invite | `POST /partner/specialists/invite`, `POST /partner/specialists/{id}/invite/resend`, `POST /pro/invite/accept` (API 1.47.0, V33) | BACKEND_INTEGRATED | `SpecialistInviteApiTest` (invite/duplicate/auto-link/idempotent/resend/expiry/deactivated); Business invite-form widget test; Pro accept-invite widget test | Invite delivery is a DEV mock behind the `InviteNotifier` seam (prod refuses to start on mock); acceptance proves the phone through Keycloak OTP — no invite code exists. Employment type/role semantics stay out (single «Мастер» role in MVP, owner decision). |

## Company profile (refs 63-64)

| # | File | Screen | Implementation | API / backend | UI | Tests | Remarks |
|---|---|---|---|---|---|---|---|
| 63 | `11.19.45 (1).jpeg` | Edit company | `shell/company_edit_screen.dart` ref-63 rebuild (2026-12-15): header card with verified pill, labelled fields with live counters, read-only legal card; email/BIN absent from the partner-profile contract | `PUT /partner/profile` (API 1.36.0): partner columns + ACTIVE application mirrored in one transaction; legal data (official name, registration, sector) is read-only and never accepted | BACKEND_INTEGRATED | `PartnerContractsApiTest.partnerProfileStartsEmptyUpdatesAndStaysTenantScoped`; `company_profile_test` edit-save case (legal fields absent from the PUT body); DEV tour capture run 49038729966 at `artifacts/screenshots/home-services/business/light/63-company-edit.png` | B14 closed and deployed (DB V26 run 49036859938, deploy 49037132768). Logo editing keeps the existing onboarding logo endpoints (unchanged). The captured fixture partner has empty profile fields (created by Control without an application) — the form renders them honestly empty. |
| 64 | `11.19.45 (2).jpeg` | Company profile hub | hub at the top of the profile tab (`shell/profile_screen.dart` + `shell/company_profile.dart`, wired through `HomeShell`/`BusinessApp` when an onboarding API is present); edit button opens ref 63 when the host provides the callback | `GET /partner/profile` preferred (fallback `GET /business-onboarding` on older servers), slugs resolved via `GET /business-onboarding/setup`; `GET /partner/schedule` for the work-hours row | UI_IMPLEMENTED | `company_profile_test` (parsing/slug resolution incl. partner-profile fallback, hub content, edit-button callback, error+retry, RU/KK/EN dark 320dp 200%) | Rebuilt to the reference (2026-12-14): violet header (sparkle+wordmark, centered title, overflow edit menu), company card (lavender building tile, trade/legal names, mint ACTIVE pill, tap-to-edit), grouped sections Основная информация / Контактные данные / Адрес и график работы with right-aligned real values and a formatted schedule row («Пн–Сб, 09:00–19:00» ranges from the partner schedule), then a group card (account, notifications now wired from the shell, reviews, disputes, support dialog). The reference e-mail row is not shown (company profile has no e-mail field). The ref «Безопасность» row is deliberately absent: `/me/security` is consumer-role only, so a Business entry would be fake until the backend widens own-subject access. No DEV capture of the hub yet (local harness comparison done; DESIGN_VERIFIED pending a healthy capture run). |

## Consumer catalog views (refs 57-62)

| # | File | Screen | Status | Remarks |
|---|---|---|---|---|
| 57 | `11.19.41 (4).jpeg` | Consumer catalog — Plumbing | Not a Business screen | Cross-app view of the Client catalog; tracked in `docs/client/CLIENT_IMPLEMENTATION_MATRIX.md` (`HOME-02`). |
| 58 | `11.19.43.jpeg` | Consumer catalog — Climate | Not a Business screen | Same. |
| 59 | `11.19.43 (1).jpeg` | Consumer catalog — Furniture assembly | Not a Business screen | Same. |
| 60 | `11.19.44.jpeg` | Consumer catalog — Electrical | Not a Business screen | Same. |
| 61 | `11.19.44 (1).jpeg` | Consumer catalog — Repair | Not a Business screen | Same. |
| 62 | `11.19.45.jpeg` | Consumer catalog — Cleaning | Not a Business screen | Same. |

## Needs owner clarification

| ID | Question | Why it cannot be guessed |
|---|---|---|
| D1 | Resolved. Ref 28 is the completion checklist. | Ref 32 is the dispute screen. |
| D2 | Resolved. Ref 33 is the services list in `11.19.36 (5).jpeg`. | 68 files, 68 rows. |
| D3 | Resolved. Details, statistics and editing are refs 40–42. | `11.19.38 (1).jpeg` through `11.19.38 (3).jpeg`. |
| D4 | Reference dashboards 11-13 differ in tab bar (Главная/Заказы/Услуги/Специалисты/Ещё) and quick actions. Is the current 5-tab shell (Обзор/Заявки/Команда/Услуги/Профиль) still acceptable? | **Resolved by the owner's full-plan task §7 (2026-12-12): Главная/Заказы/Услуги/Команда/Профиль.** Implemented in the full-plan batch; the reference's «Специалисты»/team naming stays «Команда» per that instruction. |
| D5 | Ref 24 "Order execution progress" and ref 29 "Order history" overlap. Is the timeline expected inside the order screen or as a separate screen? | Depends on whether the partner timeline endpoint (B4) is approved and how much of it is shown. |
| D6 | Ref 28 implies Business completes orders, but currently only Pro completes and the consumer confirms. Should Business get a completion confirmation action? | Changes the order state machine — backend/owner decision. |
| D7 | Ref 57-62 consumer catalog screens sit in the Business reference set. Confirm they are context only and should not appear in the Business app. | The README says "cross-app view", but the owner may want a preview. |

## Blockers (exact contracts needed; no backend changes made in this lane)

| ID | Need | Proposed contract |
|---|---|---|
| B1 | New-order decision deadline (ref 17 timer) | **Closed (combined API 1.43.0, Flyway V31):** `decisionDeadline` on consumer/partner views = creation + 30 min; a 30 s sweeper CAS-declines due pendings (`auto_decline` event, actor `system` — feeds consumer + partner notifications), lazy expiry on reads/decisions makes late confirms fail deterministically (`409 decision_deadline_expired`). Business queue/detail show the countdown. The dedicated incoming screen (ref 17 UI) remains to be built over this contract. |
| B2 | Customer identity/phone for an incoming order (ref 17-18) | **Closed as DEV-mock call-through (combined API 1.45.0, Flyway V32; owner decision 2026-12-13):** partner/Pro views carry only the masked `customerName` (first name + surname initial); `POST /partner/booking-requests/{id}/call` creates/reuses a `booking_call_session` via the `CallProvider` seam — `mock` mode on DEV/TEST (places no call, labelled honestly in API + UI), fail-fast in prod until a real telephony provider replaces the bean. No phone number is stored or exposed anywhere in partner/Pro payloads (test-asserted). |
| B3 | Decline reasons (ref 23) | **Closed (API 1.32.0):** `POST /partner/booking-requests/{id}/decline {reason: enum(no_specialists, overloaded, out_of_scope, out_of_area, other), comment?}` (body optional); reason+comment ride on the decline `booking_event` detail, exposed to the consumer (own order events) and Control (audit). No migration. |
| B4 | Partner order timeline (refs 24, 29) | **Closed (API 1.30.0):** `GET /partner/booking-requests/{id}/events` → `[{action, fromStatus, toStatus, actorRole, at}]`, cross-tenant 404. Event details/subjects never leave the service. |
| B5 | Cancellation details (ref 30) | **Closed (combined API 1.43.0, Flyway V31; owner decision 2026-12-13):** structured `cancelReasonCategory` (changed_plans/wrong_time_or_address/price/specialist_request/no_longer_needed/other) on partner + Pro views and the Business UI; cancel inputs accept an optional `category` (free text alone reads as `other`). The consumer free text stays on the cancel event for the consumer and Control only — never in partner/Pro payloads (test-asserted). |
| B6 | Partner disputes (refs 31, 32) | **List closed (API 1.30.0)** and **partner thread closed (API 1.62.0, Flyway V36):** `GET/POST /partner/booking-requests/{id}/disputes/{disputeId}/messages` (authorRole `business`, tenant-scoped, client-UUID idempotent, 409 once decided) + partner photo reserve/confirm/view trio; `dispute_message.author_role` widened with `business` (V36); OpenAPI `authorRole` enum now `[consumer, control, pro, business]`. 231 operations. Client detail screen is the next wave (row 32). |
| B7 | Service images read side (refs 37, 46) | **Closed (combined API 1.35.0):** `Service.imageUrl` cover on service views + `GET /partner/services/{id}/gallery` → `[{id,url,revision,order,available}]` + `DELETE .../gallery/{imageId}` soft-hide. Consumer catalog invisibility of hidden rows verified in tests. |
| B8 | Service statistics (ref 41) | **Half-closed (combined API 1.38.0):** `GET /partner/services/{id}/stats` returns booking counters only. `views`/`conversion`/`revenue` stay absent by design — no view tracking exists server-side and inventing counters would be fabrication; adding view tracking is a separate product/instrumentation decision. |
| B9 | Specialist phone/profile fields (refs 49, 68) | **Closed except role/invite (combined API 1.39.0, Flyway V28):** `phone` column added with the `+` pattern check; `specialtyRu/Kk/En` + `experienceYears` (existing V16 columns) exposed on `SpecialistView` and writable via partner create/update (null = unchanged). `employmentType`/role (master/foreman/manager) and Pro invite remain open: role semantics for assignment and account provisioning are product/identity decisions (B13), not guessed here. |
| B10 | Per-specialist schedule (refs 51, 65) | **Closed for the weekly grid (combined API 1.42.0, Flyway V30):** `GET/PUT /partner/specialists/{id}/schedule` → `Schedule` (weekday 1–7 start/end, whole replace, `422 invalid_schedule` on duplicate weekday or end≤start; cross-tenant 404 `specialist_not_found`). Empty days = no personal restriction. Assignment to a slot outside the specialist's hours is refused (`409 specialist_not_available`, Almaty wall-clock, slot must fit fully inside the weekday window). Since API 1.43.0 (V31) the grid is availability-aware: slots without an eligible specialist (active, on shift, hours covering, no overlapping live job) are `available=false` and create/reschedule fail `409 no_specialist_available`. Date exceptions remain open (no reference editor). |
| B11 | Specialist aggregates (refs 52, 55) | **Closed except onTime (API 1.37.0):** `GET /partner/specialists/{id}/stats` → `{completedOrders, activeOrders, publishedReviews, ratingAvg}` from stored rows (published-reviews semantics mirror `ProMeView`). `onTimePercent` deliberately absent: no server definition of on-time exists (slot vs actual start), inventing one is a product decision. Team-wide screen (ref 52) shipped Flutter-only over this endpoint (per-specialist rows sorted by completed orders); on-time semantics remain the open product decision. |
| B12 | Order amount in the partner view (refs 14, 54) | **Contract closed (API 1.30.0):** `PartnerBookingRequest.priceType/priceFrom/currency` (creation snapshot, integer tenge) shown in queue/detail for `fixed`/`from`. Revenue KPI still not rendered: summing mixed `fixed`/`from` snapshots (and excluding negotiable/diagnostics jobs) needs a product decision on what the number means. Payment state remains out of the partner view. |
| B13 | Employee invite (ref 68) | **Closed as invite + verified-phone auto-link (combined API 1.47.0, Flyway V33; owner decision 2026-12-13):** `POST /partner/specialists/invite` creates an unlinked off-shift specialist with a 7-day pending invite (`inviteStatus`, delivery behind the `InviteNotifier` seam — mock on DEV/TEST, fail-fast in prod); `POST .../invite/resend` refreshes it. The master confirms the number via the existing Keycloak phone OTP in Pro and `POST /pro/invite/accept` auto-links by the Identity-verified phone (read via the admin seam, never from the request; idempotent; ambiguous multi-company matches refused `409 invite_conflict`). One role only («Мастер»); deactivation removes company access while the Pro account stays intact. Manual Control linking remains a fallback. |
| B14 | Company profile edit after approval (ref 63) | **Closed (API 1.36.0, Flyway V26):** `GET/PUT /partner/profile`; partner columns backfilled from the ACTIVE application and mirrored back on update; legal fields stay read-only. Deploy needs the DB workflow (V26) before the image deploy. |

## Queue (next work, in order)

1. **Owner triage of D5-D7 and approval of B1-B14.** Nothing blocked above should be implemented by guessing.
2. **Visual sweep for screens 1-10** (auth/onboarding) against the references, plus the existing order/service/team
   screens; needs the shared DEV emulator slot, so it belongs to the lane that holds it.
3. **Business dashboard parity (refs 11-14):** done in the full-plan batch (greeting, quick-action grid, 5-tab shell per
   owner task §7, today/assignment/attention metrics). Remaining: revenue KPI waits for B12; DEV capture still owed.
4. **Company profile hub (ref 64)** delivered read-only in this batch; editing still waits for B14 (ref 63).
5. **Service wizard (refs 34-39)** as a UI-only rework of the existing single form when the owner wants the step
   flow; photo upload exists for existing services, but wizard step ordering and gallery reads wait for B7.
6. **Order timeline/disputes (refs 29-32)** closed in the partner-contracts batch (B4/B6); deployed state still owed (see Verification).

## Verification for this branch

- Cross-app deadline polish (2026-12-14, branch `feat/crossapp-deadline-polish`, API 1.49.0 fields-only stacked on #359 1.48.0):
  `OrderCard.decisionDeadline` + `autoDeclined` on the consumer surface; Client pending cards show the
  countdown and auto-declined cards explain themselves, the cancel sheet sends the picked B5 category;
  Pro job detail shows the masked customer name and the cancelled category. Backend full suite +
  bootJar green locally (new OrdersApiTest deadline/auto-declined case); Client orders suites green
  (53 passed incl. new countdown/auto-declined/category tests); Pro Flutter **55 passed, 2 skipped**.
  No migration (reads V31 columns). PR #360 (`88604df`; one emulator smoke job cancelled at 30m, rerun
  green). **Deployed image-only:** deploy run 49229356794 (digest `sha256:811aa4bf…`); live re-verified
  after: health UP, api-docs **221 ops** with `decisionDeadline` + `autoDeclined` on OrderCard.
- Incoming-order batch (2026-12-13, branch `feat/business-incoming-order`, Flutter-only, no contract change):
  analyze clean, **114 passed, 2 skipped** (new ref-17 widget test; four pending-flow tests re-routed through
  the incoming screen's details button). No backend deploy needed; device frame owed (fixtures hold no
  pending order for the fixture partner).
- Specialist-invite batch (2026-12-13, branch `feat/business-specialist-invite`, API 1.47.0/221 ops stacked on #350 fields-only 1.46.0, V33):
  backend full `./gradlew test bootJar` BUILD SUCCESSFUL locally (new `SpecialistInviteApiTest`:
  invite → verified-phone auto-link → idempotent accept, duplicate-phone conflict, expiry, deactivated,
  resend, cross-tenant negatives); Business Flutter analyze clean, **111 passed, 2 skipped**; Pro Flutter
  analyze clean, **52 passed, 2 skipped** (accept-invite waiting-state test). PR #353 (`9826af3`; first
  main image build hit Maven 429, rerun published). **Deployed:** DB run 49162723275 (V33), deploy run
  49162818336 (digest `sha256:b09dd4a1…`); live api-docs re-verified (**221 ops**, invite + accept paths
  present). The deploy self-check proves the load-bearing Admin REST read works with the service token
  (token OK, `GET users: 1`, realm-management view/query-users present) — the same permission
  `verifiedPhone` uses — but a live end-to-end auto-link with a brand-new phone is **not** claimed: it
  needs a fresh fixture user through the Pro tour. Business tour **49164670865** success (APK run
  49163203393 on `0a89ea0`; three earlier attempts died with emulator ColorBuffer crashes right after
  the OTP submit — infra, recorded) at
  `artifacts/screenshots/home-services/business/light/68-invite-specialist.png`. That run's today-summary
  step skipped (overview changed by the parallel #355 auto-refresh batch; RU/KK ref-14 frames stand).
- Call-through batch (2026-12-13, branch `feat/business-call-through`, API 1.45.0/218 ops stacked on
  #345's 1.44.0/217, V32): backend
  full `./gradlew test bootJar` BUILD SUCCESSFUL locally (new masked-name/call tests incl. cross-tenant 404
  and session reuse; MigrationRoleIsolation over V32); Flutter analyze clean, **110 passed, 2 skipped**
  (new call-dialog widget test). DEV fixtures now set the demo customer's profile name so `customerName`
  renders on device; the tour gained a best-effort call-session step. PR #348 (`005c22b`; first CI DEV APK
  job hit Maven 429, rerun green). **Deployed and captured:** DB run 49155756083 (V32), deploy run
  49155896495 (digest `sha256:194c1347…`); live api-docs re-verified before the capture (**218 ops**, call
  path present). Fixtures run 49156354177 set the demo customer's profile name; tour **49156453275**
  success (APK run 49155360875, no skipped steps) at
  `artifacts/screenshots/home-services/business/light/18-call-session.png` — masked «Демо Т.», call button
  and the honest mock dialog on the emulator.
- Deadline/availability/category batch (2026-12-13, PR #339 `40e39ec`, API 1.43.0, V31): backend full
  `./gradlew test` BUILD SUCCESSFUL locally (new deadline-expiry, slot-availability and explicit-category
  tests; other fixtures gained an on-shift specialist), Flutter analyze clean, **109 passed, 2 skipped**
  (new countdown/category widget test). CI: first `home-services` job timed out in the container smoke —
  root cause was the new non-daemon scheduler thread keeping the one-shot migrate JVM alive; fixed by
  disabling the sweeper in the migrate profile, rerun green incl. smoke (4m39s). **Deployed and captured:**
  DB run 49149201710 (V31), deploy run 49149297951 (digest `sha256:56933815…`); live api-docs re-verified
  before the capture. Business tours **49149778421** and **49150675635** success (APK run 49148776270), no
  skipped steps; the DEV fixture set currently holds no pending order for the fixture partner (earlier
  pendings auto-declined after their grace window), so the countdown is evidenced by backend + widget
  tests rather than a device frame.
- Locale-captures batch (2026-12-13, script-only PRs #326/#327/#328/#329): `--business-locale ru|kk` switches
  the signed-in shell post-login; the tour gained the ref-14 today-summary step. **RU tour 49128797948 success**
  (first RU attempt 49128032094 timed out on guessed order-details labels — shipped titles are
  Заявка/Өтінім, fixed in #327; the RU today frame in that run still showed the dashboard tile, superseded by
  #328's tap-through). **KK tour 49130687936 success with no skipped steps** (13 screens; #329 swipe-search
  fixed the below-fold schedule button that the first KK run 49129665074 had skipped). Committed:
  `ru/51-employee-schedule.png`, `ru/16-orders.png`, `kk/51-employee-schedule.png`, `kk/14-today-summary.png`,
  `kk/16-orders.png`. Five sign-ins were used within the hour (EN + 2×RU + 2×KK), at the Keycloak 5/phone/h
  limit. The RU TodayScreen re-tour first hit the emulator ColorBuffer flake at the OTP form (run 49133071439,
  infra, no app fault); the retry after the OTP window cleared, **49134671339 success with no skipped steps**,
  committed `ru/14-today-summary.png`.
- Specialist-schedule batch (2026-12-13): backend targeted suites green locally (`PartnerContractsApiTest`
  incl. the new `specialistScheduleGatesAssignmentButNotTheSlotGrid`, `ContractDriftTest` 216 ops, API 1.42.0,
  `TeamScheduleApiTest`); Flutter analyze clean, **108 passed, 2 skipped**; capture-script unit tests 11 OK.
  PR #323 CI: first attempt failed on Maven Central 429 (both docker jobs), rerun of the failed jobs green;
  squash-merged `d36dbf9`. **Deployed and captured:** DB migrate run 49125472690 (V30 + grants, digest
  `sha256:d79da15e…`), deploy run 49125607400; since #324 landed on main during the deploy, the latest-main
  image was redeployed (run 49126067641, digest `sha256:2cd741e5…` from `230306c`) and live
  `GET /v3/api-docs` re-verified before capturing (**216 operations**, `/partner/specialists/{id}/schedule`
  present). Tour run **49126560137** (APK run 49125508218, EN) success, at
  `artifacts/screenshots/home-services/business/light/51-employee-schedule.png` (fixture specialist has no
  personal hours yet — every day off, i.e. no restriction; the editor itself is rendered from the live API).
- KUNDE map batch (2026-12-13): backend targeted suite incl. `ContractDriftTest` (fields only, combined API 1.40.0)
  and the coords assertion in `PartnerContractsApiTest`; Flutter analyze clean, **107 passed, 2 skipped**
  (map-builder seam: present with a point, absent without). `flutter pub get` resolves `kunde_maps_sdk` 0.3.0
  pinned by git commit `74afd2f…`. **Deployed and captured:** image run 49108648559 digest
  `sha256:61f055ae…81212`, deploy run 49096227556... (superseded same day by current-main image
  `sha256:55e5b8bb…78625` run 49092409376 after a parallel-lane overwrite — see the B11 note; live api-docs
  214 ops). Fixture orders gained stored points (PR #306: coordinates on creation + urgent `with_point`
  Z-100050; fixtures run 49111178333), the tour learned to open the urgent card first (PR #308), and clean tour
  **49111976171** on APK run 49108648688 captured the map section: widget + destination marker + attribution
  render on the emulator; PMTiles graphics stay blank there (GL/tile fetch in CI emulator), so tile painting
  itself is **not** claimed from this capture.
- Specialist-fields batch (2026-12-13): backend full gradle suite **BUILD SUCCESSFUL** locally (incl. `MigrationRoleIsolationTest` over V28 and the
  new profile-fields round-trip test, `ContractDriftTest` unchanged count (fields only, combined API 1.39.0);
  Flutter analyze clean, **105 passed, 2 skipped**. **Not deployed yet:** DB workflow (V28) → image → deploy owed;
  the app degrades honestly on the old backend (new fields absent/null).
- Activity-calendar batch (2026-12-13): Flutter-only over the existing partner bookings list — analyze clean,
  `flutter test` **104 passed, 2 skipped** (activity day counts/empty day/month navigation; employee flows adapted
  to the taller profile). Tour gains a best-effort activity-calendar step after the employee capture.
- Team-statistics batch (2026-12-13): Flutter-only over the deployed B11 endpoint — analyze clean, new
  `mvp_batch_test` team-statistics case (sorting + per-specialist calls); full suite count in the PR. Tour gains a
  best-effort team-statistics step before the employee step.
- Service-stats batch (2026-12-12): backend full gradle suite **BUILD SUCCESSFUL** locally (new
  `serviceStatsCountStoredBookingsByStatus`: counters follow the lifecycle arrived→completed, cross-tenant 404,
  consumer 403; `ContractDriftTest` 214 / combined API 1.38.0). Flutter: analyze clean, **102 passed, 2 skipped**
  (counters card render + failure/retry; existing form flows adapted to the taller form). **Deployed 2026-12-13:**
  image run 49095855491 digest `sha256:076205db…cd5d5`, deploy run 49096227556 success (live 214 ops, both stats
  paths present); tour run **49096581136** on APK run 49095855539 captured the counters card with real DEV values
  (total 8 / active 4 / completed 2 / cancelled 1 / declined 1) directly above the photos section.
- Stats batch (2026-12-12): backend full gradle suite **BUILD SUCCESSFUL** locally (new
  `specialistStatsAggregateCompletedAndPublishedReviewsOnly`, `ContractDriftTest` 213 / combined API 1.37.0);
  Flutter analyze clean, **100 passed, 2 skipped**. **Deployed and device-verified 2026-12-13:** first deploy reached
  Render but a parallel lane's older image then overwrote DEV (live api-docs dropped to 212 ops without the stats
  path — that rollback, not app code, caused the device statistics-card error in tours 49047017021/49090068868;
  DEV smoke step added by PR #285 proved it with a 404 `not_found`). Re-deployed current-main image
  `sha256:55e5b8bb…78625` (from `e064b59`, run 49092409376 success; live 213 ops incl. stats path). Tour employee
  step hardened (poll in place + throttled Retry, PR #278/#280); clean tour **49092626252** captured
  `49-employee.png` with real fixture values (9 completed / 3 active / 0 published / —). Lesson: re-verify the
  live api-docs operation count after any parallel deploy, before capturing.
- Profile-edit batch (2026-12-12): backend full `./gradlew --no-daemon test` **BUILD SUCCESSFUL** locally (incl.
  `MigrationRoleIsolationTest` over V26 and the new profile test: empty→update→get, invalid city 422, invalid
  phone 400, tenant isolation, consumer 403, not_a_partner 403; `ContractDriftTest` 211 / API 1.36.0).
  Flutter: analyze clean, `flutter test` **99 passed, 2 skipped** (partner-profile loader fallback, hub edit-button
  callback, edit-screen save body without legal fields). **Deployed 2026-12-12:** DB run 49036859938 (V26),
  image `sha256:8fc556eb309232e9af1ad5dea9404b1fbbfed15de3527655e64beb458b7003e3` (from `9a15eeb`), deploy run
  49037132768 success; live api-docs = 211 operations. Tour (with the new company-edit step, PR #268/#272):
  attempt 49037382666 lost the emulator at the OTP stage (infra), attempt 49037816469 timed out on a hint-label
  predicate while its failure PNG already proved the form renders (fixed by #272 — recognized by the Save button),
  clean run **49038729966 success** on APK run 49036090463 — `63-company-edit.png` committed.
- Gallery batch (2026-12-12): backend full `./gradlew --no-daemon test` **BUILD SUCCESSFUL** locally (incl. new
  `partnerGalleryReadSideListsCoverAndHidesImages`: partner list/get/delete, cover falls back correctly, hidden
  rows invisible to consumers, cross-tenant 404, consumer 403; `ContractDriftTest` at 209 / combined API 1.35.0).
  Flutter: `flutter analyze --fatal-infos` clean, `flutter test` **95 passed, 2 skipped** (existing-gallery load +
  delete-after-confirmation widget case). **Deployed 2026-12-12:** image run 49031108040 (digest
  `sha256:dba532e6d1a0370e27b7211ed7bed23cb8bdce0f2cb3d7e83fca5f9bcbeb2f68` from `40a426b`), deploy run 49031546008
  success (no migration); live api-docs = 209 operations. Tour extended with services/photos steps (PR #264
  `efda8df`) and re-run clean: **49031954644 success** — services list and the service-photos section render on
  the deployed backend (fixture services carry no gallery rows, so no tiles/covers in the captures).
- Backend (partner-contracts batch, local PostgreSQL via Testcontainers): full `./gradlew --no-daemon test` —
  **BUILD SUCCESSFUL** (2026-12-12), including the new `PartnerContractsApiTest` (price snapshot, cancelledBy for
  business/consumer cancellations with the reason absent from the partner payload, tenant-scoped timeline with
  404 cross-tenant and no subject/detail leakage, disputes list scoping/filter/400) and `ContractDriftTest` at
  197 operations (API 1.30.0). `ReviewDisputeApiTest` and `EndpointAuthorizationGuardTest` also pass.
- `flutter analyze --fatal-infos` in `apps/zangar_business`: **No issues found**.
- `flutter test` in `apps/zangar_business`: **94 passed, 2 skipped** (pre-existing skips), including the new
  `mvp_batch_test` cases (order detail price snapshot + cancelled-by + history events; disputes list with
  server-side status filter opening the order). Four existing `ui_test` expectations were updated for the history
  load (`events:<id>` on detail open) and one photos scenario for the error SnackBar covering the chip.
- **Deployment state (updated 2026-12-12): DEPLOYED.** Image `sha256:451406a151a6762b009faf25041bfb28008b72080bf834fae445a2dfd04de79c`
  (from `0281bfe`, combined contract API 1.31.0 / 199 operations after #236+#237, drift fixed by #240/#242) deployed
  by run 49020010617 (no migration); live `v3/api-docs` shows both new partner paths and unauthenticated
  `/partner/disputes` returns 401. Post-deploy capture 49020328007 (APK run 49019011251) proves app login against
  the deployed backend. Business tour (PR #243 `29b416a`, predicate fix #245 `d753e57` — leaf accessibility nodes
  are falsy, so readiness predicates must use `is not None` chains): first tour run 49021116735 timed out on that
  predicate bug at the disputes wait while its PNGs already proved orders/history/disputes render; fixed run
  **49021967250 success** captured orders (light+dark, price line `from 8500 ₸` visible), order detail with the
  server history timeline, and the disputes list on the deployed backend — committed under
  `artifacts/screenshots/home-services/business/` (16-orders, 29-order-history, 31-disputes). Capture locale EN
  (emulator default); RU/KK device captures still owed.
- Previous batches: full-plan batch 91 passed / 2 skipped at its merge (PR #229); violet accent (PR #232) added the
  theme test (92 passed then). 72-plan reconciliation: `design/business/IMPLEMENTATION_STATUS.md`.
