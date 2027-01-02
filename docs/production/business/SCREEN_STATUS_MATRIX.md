# Business — screen status matrix

Generated 2026-12-21 from `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md` (functional, keyed by README number) and
`design/verification/business/MATRIX.md` (visual, keyed by file name). **Numbering differs between the two files** — the design
matrix numbers files in a different order from `design/home-services/business/README.md` for refs 18-30 — so this table joins on the
JPEG file name, and uses the README number. Per AGENTS.md the image content wins over a number in a task text.

Status ladder: NOT_STARTED < UI_IMPLEMENTED < BACKEND_INTEGRATED < DEV_VERIFIED < PRODUCTION_READY. **No screen is DEV_VERIFIED or
PRODUCTION_READY here**: DEV evidence exists for several flows (tours listed in the functional matrix) but there is no per-screen
RU/KK/EN × light/dark device check and the owner gates (Maven mirror, ruleset) are open. Visual status is whatever the design matrix
says; `DESIGN_IN_PROGRESS` means rebuilt and compared on the local headless harness, not device.

`DESIGN_LOCAL_VERIFIED` (2026-12-24): compared in its section pass and again in the 2026-12-23 re-verification (`design/verification/business/MATRIX.md`), only minor differences left, all recorded. Rows 11-15, 47, 56 and 63 rest instead on the «2026-12-24 home/team/company review» section of that file, which also lists their recorded absences and deviations. Local headless harness only; it is not DEV_VERIFIED.

| # | File suffix | Screen | Functional | Visual (local harness) | Flutter / API (abridged) |
|---|---|---|---|---|---|
| 01 | `11.19.30.jpeg` | Splash (dark, briefcase) | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `shell/splash.dart` (restoring-session spinner, brand mark,… ; n/a |
| 02 | `11.19.30 (1).jpeg` | Business sign-in (phone + Passkey) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/sign_in_screen.dart`: native phone entry via `zangar_ph… ; Keycloak Business client, phone OTP, PKCE |
| 03 | `11.19.30 (2).jpeg` | Confirm number (4 boxes in mock) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | Same screen, server-driven code cells; ref-03 pass (2026-12… ; Keycloak OTP (6 digits on DEV), resend/expiry/attempt limits |
| 04 | `11.19.31.jpeg` | Representative registration | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `onboarding/onboarding_flow.dart` representative step; ref-… ; `GET/PUT /business-onboarding/representative` |
| 05 | `11.19.31 (1).jpeg` | Company registration (ТОО/ИП, БИН) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | company step; ref-05 pass (2026-12-16): selectable ТОО/ИП c… ; `PUT /business-onboarding/company`, identifier claim |
| 06 | `11.19.31 (2).jpeg` | Company information (logo, contacts, address) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | profile step + logo upload; ref-06 pass (2026-12-16): tappa… ; `PUT /business-onboarding/profile`, `PUT/DELETE /logo`, pre… |
| 07 | `11.19.31 (3).jpeg` | Data verification summary | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | review step; ref-07 pass (2026-12-16): icon rows with divid… ; application view |
| 08 | `11.19.31 (4).jpeg` | Application submitted (status timeline) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | pending step; ref-08 pass (2026-12-16): vertical timeline w… ; `POST /submit`, application status |
| 09 | `11.19.32.jpeg` | Application rejected (correction list) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | rejected step, returns to the saved draft; ref-09 pass (202… ; `POST /edit`, corrections list |
| 10 | `11.19.32 (1).jpeg` | Company connected (success) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | active step; ref-10 pass (2026-12-16): stacked summary (Ком… ; `ACTIVE` application + partner |
| 11 | `11.19.32 (2).jpeg` | Home dashboard — variant A (first) | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `ui/overview_screen.dart` + `ui/home_shell.dart` ; `GET /partner/booking-requests`, `/partner/services`, `/par… |
| 12 | `11.19.32 (3).jpeg` | Home dashboard — variant B | — | DESIGN_LOCAL_VERIFIED | merged into 11 (variant only; first variant wins) ; same |
| 13 | `11.19.33.jpeg` | Home dashboard — variant C | — | DESIGN_LOCAL_VERIFIED | merged into 11 (variant only; first variant wins) ; same |
| 14 | `11.19.33 (1).jpeg` | Today summary (KPIs, needs attention) | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | removed 2027-01-02 (no V3.1 frame); Today tab `ui/overview_screen.dart` ; partner lists + `GET /partner/finance/summary` (API 1.44.0) |
| 15 | `11.19.33 (2).jpeg` | Notifications | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | Business-local `ui/notifications_screen.dart` (2026-12-15; … ; `GET /partner/notifications`, `POST /partner/notifications/… |
| 16 | `11.19.33 (3).jpeg` | Orders list | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/queue_screen.dart` ; `GET /partner/booking-requests` |
| 17 | `11.19.33 (4).jpeg` | New order incoming (accept/decline, timer) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/incoming_order_screen.dart` (ref-17 composition: bolt h… ; `PartnerBookingRequest.decisionDeadline` (API 1.43.0), mask… |
| 18 | `11.19.34.jpeg` | Order detail (incoming) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/order_screen.dart` with a KUNDE Maps order-location sec… ; partner order view (+`latitude`/`longitude`, combined API 1… |
| 19 | `11.19.34 (1).jpeg` | Accept order confirmation | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `confirmOrderAction` ref-19 bottom sheet (2026-12-15: viole… ; `POST /partner/booking-requests/{id}/confirm` |
| 20 | `11.19.34 (2).jpeg` | Order accepted (diptych export) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/order_accepted_screen.dart` post-confirm success screen… ; `POST /partner/booking-requests/{id}/confirm` (unchanged) |
| 21 | `11.19.34 (3).jpeg` | Assign master | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/specialist_picker.dart` full-screen flow (2026-12-15, w… ; `GET /partner/specialists`, per-specialist `GET .../stats` … |
| 22 | `11.19.34 (4).jpeg` | Replace master | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | same picker from the detail screen; replace mode adds the «… ; same |
| 23 | `11.19.35.jpeg` | Decline order (reasons) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/decline_screen.dart` full-screen flow (rebuilt to the J… ; `POST .../decline {reason?, comment?}` (API 1.32.0, optiona… |
| 24 | `11.19.35 (1).jpeg` | Order execution progress | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | status badge + specialist block, plus the history timeline … ; `GET /partner/booking-requests/{id}/events` (API 1.30.0); P… |
| 25 | `11.19.35 (2).jpeg` | Estimate for order (approval status) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/estimate_detail_screen.dart` full screen (2026-12-15) o… ; `GET /partner/booking-requests/{id}/estimates` (incl. lines… |
| 26 | `11.19.35 (3).jpeg` | Reschedule date/time (business-initiated) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/reschedule_screen.dart` full-screen flow (2026-12-15, w… ; `GET /services/{id}/slots`, `POST .../reschedule` |
| 27 | `11.19.35 (4).jpeg` | Photo report (before/after) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | dedicated photo-report screen (2026-12-16) + inline strip i… ; `GET .../photos`, `GET .../photos/{id}/view` |
| 28 | `11.19.36.jpeg` | Complete order (checklist) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `CompleteOrderScreen` (owner decision D6: company owner/manager, reason required, audited) ; `POST /api/v1/partner/booking-requests/{id}/complete` |
| 29 | `11.19.36 (1).jpeg` | Order history (chronology) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/order_history_screen.dart` full screen opened from the … ; `GET /partner/booking-requests/{id}/events` → `[{action, fr… |
| 30 | `11.19.36 (2).jpeg` | Cancelled order (reason, initiator) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | dedicated ref-30 cancelled card on the order detail (2026-1… ; `PartnerBookingView.cancelledBy` (actor role of the cancel … |
| 31 | `11.19.36 (3).jpeg` | Disputes list | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/disputes_screen.dart` (profile entry, status filter chi… ; `GET /partner/disputes?status=` (API 1.30.0), newest first,… |
| 32 | `11.19.36 (4).jpeg` | Dispute detail (positions of parties) | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `ui/dispute_detail_screen.dart` full screen (2026-12-16) op… ; per-order disputes (reason/description/status/resolution); … |
| 33 | `11.19.36 (5).jpeg` | My services list | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/services_screen.dart` (cover image on the card since th… ; `GET /partner/services` (`Service.imageUrl`, combined API 1… Review 2026-12-24: order count per card from stats, «…»/back and bottom shell not in the capture (`ref33_review2_cmp.jpg`). |
| 34 | `11.19.37.jpeg` | Add service — step 1: category | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `ServiceFormScreen` category dropdown; new categories brows… ; `GET /partner/categories` Review 2026-12-24: no «…» menu (`ref34_review2_cmp.jpg`). |
| 35 | `11.19.37 (1).jpeg` | Add service — step 2: main info | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | same form ; `POST /partner/services` Review 2026-12-24: no «Требуется выезд» field, extra required executor/hours card (`ref35_review2_cmp.jpg`). 2026-12-29: a «Город» card appears only when the company profile has no usable city (deviation: not in the reference; owner rule - no city is assumed for a new service). With a company city the local capture is identical before and after; `test/service_city_test.dart` covers RU/KK/EN, both themes. Not verified: DEV capture, device. |
| 36 | `11.19.37 (2).jpeg` | Add service — step 3: price & options | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | same form (price, included, hours, slot, master name) ; same Review 2026-12-24: only «Цена от»: fixed/range has no partner read side (`ref36_review2_cmp.jpg`). |
| 37 | `11.19.37 (3).jpeg` | Add service — step 4: photos | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/service_photos.dart` section in the edit form of an exi… ; `POST .../gallery` reserve + presigned PUT + `POST .../gall… Review 2026-12-24: no drag-and-drop hint, server limits 2 MB (`ref37_review2_cmp.jpg`). |
| 38 | `11.19.37 (4).jpeg` | Add service — step 5: review & publish | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | form save ; `POST /partner/services` Review 2026-12-24: extra hours/master/add-on rows (`ref38_review2_cmp.jpg`). |
| 39 | `11.19.38.jpeg` | Service published (success) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ServicePublishedScreen` pushed by the services list and th… ; server-created `Service` (title/price/active/category/durat… Review 2026-12-24: vector badge instead of 3D art, moderation variant (`ref39_review2_cmp.jpg`). |
| 40 | `11.19.38 (1).jpeg` | Service details | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | new `ui/service_details_screen.dart` (2026-12-15), opened f… ; partner service view + `GET /partner/categories` + `GET /pa… Review 2026-12-24: «…» menu opens status/edit (`ref40_review2_cmp.jpg`). |
| 41 | `11.19.38 (2).jpeg` | Service statistics | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | statistics card in the edit form (`_serviceStatsCard`, stat… ; `GET /partner/services/{id}/stats` (combined API 1.38.0): `… |
| 42 | `11.19.38 (3).jpeg` | Edit service | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ServiceFormScreen(existing:)`; appbar title now «Редактиро… ; `PUT /partner/services/{id}` Review 2026-12-24: extra required master/included/hours below the mock fields (`ref42_review2_cmp.jpg`). |
| 43 | `11.19.39.jpeg` | Service status (activate/deactivate) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/service_status_screen.dart` dedicated screen (2026-12-1… ; `POST /partner/services/{id}/activate/deactivate` Review 2026-12-24: «Переходы» has no source («—»), «Архивировать» instead of delete (`ref43_review2_cmp.jpg`). |
| 44 | `11.19.39 (1).jpeg` | Deactivate service confirmation | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `_DeactivateServiceSheet` (pause icon, reference copy, conf… ; `POST /partner/services/{id}/deactivate` (unchanged) Review 2026-12-24: matches (`ref44_review2_cmp.jpg`). |
| 45 | `11.19.39 (2).jpeg` | Categories list | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/service_categories_screen.dart` (this branch) ; `GET /partner/categories` + `GET /partner/services` (counts… Review 2026-12-24: refresh instead of «…», Material icons (`ref45_review2_cmp.jpg`). |
| 46 | `11.19.39 (3).jpeg` | Services in category | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/service_categories_screen.dart` category detail (this b… ; same; "add service" prefills the category Review 2026-12-24: refresh instead of «…», archived offers hidden (`ref46_review2_cmp.jpg`). |
| 47 | `11.19.39 (4).jpeg` | Team (employees list) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/team_screen.dart` ; `GET /partner/specialists` |
| 48 | `11.19.40.jpeg` | Add employee | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `SpecialistFormScreen` full-screen flow (2026-12-15; was a … ; `POST /partner/specialists` (optional profile fields, combi… |
| 49 | `11.19.40 (1).jpeg` | Employee profile | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/employee_screen.dart` + statistics card (stats batch) ; `GET/PUT /partner/specialists/{id}`, `GET /partner/booking-… |
| 50 | `11.19.40 (2).jpeg` | Edit employee profile | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `SpecialistFormScreen` full-screen flow opened from the emp… ; `PUT /partner/specialists/{id}` (optional profile fields; n… |
| 51 | `11.19.40 (3).jpeg` | Employee work schedule (weekly) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/specialist_schedule_screen.dart` from the employee prof… ; `GET/PUT /partner/specialists/{id}/schedule` (combined API … |
| 52 | `11.19.40 (4).jpeg` | Team statistics | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/team_stats_screen.dart` from the Team tab, rebuilt to t… ; `GET /partner/team-stats?from&to` (period pills Сегодня/Нед… |
| 53 | `11.19.41.jpeg` | Employee activity calendar | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `ui/employee_activity_screen.dart` from the employee profil… ; `GET /partner/booking-requests` (incl. `slotMinutes` durati… |
| 54 | `11.19.41 (1).jpeg` | Employee orders | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `ui/employee_screen.dart` orders screen: identity card, cou… ; `GET /partner/booking-requests` filtered by `specialistId`;… |
| 55 | `11.19.41 (2).jpeg` | Employee reviews (rating breakdown) | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | `ui/employee_reviews_screen.dart` from the employee profile… ; `GET /partner/booking-requests`, then `GET /partner/booking… |
| 56 | `11.19.41 (3).jpeg` | Employee actions + deactivate sheet | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | employee profile actions: edit, deactivate/activate bottom … ; `PUT /partner/specialists/{id}` (`active`) |
| 65 | `11.19.45 (3).jpeg` | Employee week schedule (calendar grid) | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | same editor as ref 51 (`ui/specialist_schedule_screen.dart`… ; same as ref 51 |
| 66 | `11.19.46.jpeg` | Pro account linking status | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | linking card in the employee profile opening the dedicated … ; `linked` flag on `Specialist`; refresh reloads the list |
| 67 | `11.19.47.jpeg` | Activate employee confirmation | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | ref-67 activation bottom sheet on the employee profile (nam… ; `PUT /partner/specialists/{id}` |
| 68 | `11.19.47 (1).jpeg` | Invite employee | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | Team app-bar invite (`SpecialistForm` invite mode) + pendin… ; `POST /partner/specialists/invite`, `POST /partner/speciali… |
| 63 | `11.19.45 (1).jpeg` | Edit company | BACKEND_INTEGRATED | DESIGN_LOCAL_VERIFIED | `shell/company_edit_screen.dart` ref-63 rebuild (2026-12-15… ; `PUT /partner/profile` (API 1.36.0): partner columns + ACTI… |
| 64 | `11.19.45 (2).jpeg` | Company profile hub | UI_IMPLEMENTED | DESIGN_LOCAL_VERIFIED | hub at the top of the profile tab (`shell/profile_screen.da… ; `GET /partner/profile` preferred (fallback `GET /business-o… |
| 57 | `11.19.41 (4).jpeg` | Consumer catalog — Plumbing |  | NOT_AUDITED | Not a Business screen ; Cross-app view of the Client catalog; tracked in `docs/clie… |
| 58 | `11.19.43.jpeg` | Consumer catalog — Climate |  | NOT_AUDITED | Not a Business screen ; Same. |
| 59 | `11.19.43 (1).jpeg` | Consumer catalog — Furniture assembly |  | NOT_AUDITED | Not a Business screen ; Same. |
| 60 | `11.19.44.jpeg` | Consumer catalog — Electrical |  | NOT_AUDITED | Not a Business screen ; Same. |
| 61 | `11.19.44 (1).jpeg` | Consumer catalog — Repair |  | NOT_AUDITED | Not a Business screen ; Same. |
| 62 | `11.19.45.jpeg` | Consumer catalog — Cleaning |  | NOT_AUDITED | Not a Business screen ; Same. |
