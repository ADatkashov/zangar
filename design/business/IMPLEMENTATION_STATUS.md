# ZANGAR Business — IMPLEMENTATION_STATUS (72-plan reconciliation)

Created: 2026-12-12, branch `business-mvp-full` (base `main` `baddaf6`).
Authoritative per-screen matrix remains `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md`;
this document reconciles the owner's 72-mock plan (task sections 1–9) with what the
repository actually contains, per the owner's own instruction to verify before claiming.

## Reconciliation findings (verified against the repo, not assumed)

1. **There is no `design/business/` folder with 72 mocks.** The owner's actual set lives in
   `design/home-services/business/`: **68 mapped JPEGs + 1 unmapped file**
   (`WhatsApp Image 2026-12-12 at 11.19.36 (5).jpeg`) = 69 files, mapped in that folder's
   `README.md` (#01–#68). The 72 numbers in the task plan are a superset plan; several plan
   numbers are UI states of one screen (empty/offline/error/skeleton), wizard steps collapsed
   into one form, or duplicate dashboard variants — not separate files.
2. **Refs #57–#62 are Consumer (Client) catalog screens**, not Business screens. They are
   tracked in `docs/client/CLIENT_IMPLEMENTATION_MATRIX.md` and are not Business work items.
3. **Refs #12, #13 are variants** of dashboard #11; **#20** is a presentation diptych, not a
   screen. **#28/#32 mapping conflict** (same file mapped twice) and **#40–#42 shift** are
   recorded as D1/D3 in the business matrix — owner clarification still needed there.
4. **Bottom navigation** now follows the task §7 exactly — Главная / Заказы / Услуги /
   Команда / Профиль — resolving matrix question D4 by the owner's explicit instruction.
5. **OTP** is 6 digits from the Keycloak server challenge (AGENTS.md rule); the 4-box
   reference #03 is a visual mock and is not reproduced.
6. **DEV screenshots:** the dashboard (plan 11) was captured on the emulator with a real
   DEV login on the accent build (run 49012150430, artifact 16632569998; light+dark, EN
   locale of the emulator), committed at
   `artifacts/screenshots/home-services/business/{light,dark}/11-home.png`, and visually
   compared with ref 11 (matches: greeting, quick actions, metrics, 5 tabs; kept deltas:
   no revenue KPI — B12, analytics tile opens the today summary). Every other screen
   remains below `VERIFIED_ON_DEV` until its own capture exists.

Status vocabulary (task §23): `TODO`, `IN_PROGRESS`, `IMPLEMENTED`, `TESTED`,
`VERIFIED_ON_DEV`, `BLOCKED`. `IMPLEMENTED` here means code exists on the existing
API 1.27.0 contract and local widget/unit tests pass; it is not device evidence.

## Section 1 — Auth & company connection (plan 01–10 → refs 01–10)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 01 | Splash | ref 01 | `shell/splash.dart` | IMPLEMENTED | — | `shell_test`, `welcome_test` | Briefcase art/dark gradient not reproduced |
| 02 | Welcome + phone sign-in | ref 02 | `ui/sign_in_screen.dart` | IMPLEMENTED | Keycloak `zangar-business`, PKCE S256 | `onboarding_sign_in_test` | Passkey via browser fallback only |
| 03 | 6-digit OTP confirm | ref 03 (4-box mock) | same screen, server-length cells | IMPLEMENTED | Keycloak phone OTP | `onboarding_sign_in_test` | 6 digits always (Identity wins over mock) |
| 04 | Representative registration | ref 04 | `onboarding/onboarding_flow.dart` | IMPLEMENTED | `GET/PUT /business-onboarding/representative` | `onboarding_flow_test`; prior DEV captures of screens 2–8 recorded in NEXT_TASK | DEV consent fixture only; real legal texts are owner config |
| 05 | Company registration | ref 05 | company step | IMPLEMENTED | `PUT /business-onboarding/company` | `onboarding_flow_test` | same |
| 06 | Company information | ref 06 | profile step + logo upload | IMPLEMENTED | `PUT /business-onboarding/profile`, logo PUT/DELETE | `onboarding_flow_test` | same |
| 07 | Verification summary | ref 07 | review step | IMPLEMENTED | application view | `onboarding_flow_test` | same |
| 08 | Submitted / status | ref 08 | pending step | IMPLEMENTED | `POST /submit`, status | `onboarding_flow_test` | timeline shown is application's, not Control's |
| 09 | Rejected with corrections | ref 09 | rejected step → draft | IMPLEMENTED | `POST /edit` | `onboarding_flow_test` | — |
| 10 | Company connected | ref 10 | active step → cabinet | IMPLEMENTED | `ACTIVE` application + partner | `onboarding_flow_test`; DEV activation recorded in NEXT_TASK | success only from server `ACTIVE` |

## Section 2 — Home (plan 11–13 → refs 11–15)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 11 | Dashboard | ref 11 (A; 12/13 variants) | `ui/overview_screen.dart` tab 0 «Главная» | VERIFIED_ON_DEV | `GET /partner/booking-requests`, `/partner/services`, `/partner/specialists` | `ui_test`, `mvp_batch_test`; capture run 49012150430 light+dark at `artifacts/screenshots/home-services/business/{light,dark}/11-home.png` | revenue KPI absent — partner contract has no order price (B12); capture locale EN |
| 12 | Today summary | ref 14 | `ui/today_screen.dart` + dashboard metrics today/need-assignment/need-attention (this batch) | IMPLEMENTED | partner order list | `business_screens_test`, `mvp_batch_test` | no revenue/average check (B12) |
| 13 | Notifications | ref 15 | shared `NotificationsView` from dashboard bell | IMPLEMENTED | `GET/POST /partner/notifications[/read]` | `ui_test` | no tabs/filters like the mock; push not wired (server feed is the source) |

This batch added to the dashboard: greeting header, 4-tile quick actions
(add service / schedule / specialists / today) and KPIs «Заказы на сегодня»,
«Требуют назначения», «Требуют внимания» computed from the real lists.

## Section 3 — Orders (plan 14–28 → refs 16–32)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 14 | All orders | ref 16 | `ui/queue_screen.dart` | IMPLEMENTED | `GET /partner/booking-requests` | `ui_test` | — |
| 15 | New orders | refs 16/17 | queue filter «Новые» + inline confirm/decline | IMPLEMENTED (partial) | confirm/decline actions | `ui_test`, `mvp_batch_test` | dedicated incoming screen with countdown timer: BLOCKED (B1/B2) |
| 16 | Active orders | ref 24 | queue filter «Активные» + detail status | IMPLEMENTED | partner order view | `mvp_batch_test` | no stage stepper (needs B4 timeline) |
| 17 | Completed orders | ref 16 | queue filter «Завершённые» | IMPLEMENTED | same | `mvp_batch_test` | — |
| 18 | Cancelled orders | ref 30 | queue filter «Отменённые» + cancelled-by line | IMPLEMENTED | `PartnerBookingView.cancelledBy` (API 1.30.0) | `mvp_batch_test`; `PartnerContractsApiTest` | initiator shown; consumer free-text reason deliberately not exposed (existing privacy rule) |
| 19 | Search & filters | ref 16 | search field + status chips with server-list counts (this batch) | IMPLEMENTED | client-side over fetched partner list | `mvp_batch_test` | no server search endpoint |
| 20 | New-order detail | ref 18 | `ui/order_screen.dart` | IMPLEMENTED | partner order view | `ui_test` | no customer name/call/map — contract excludes them by design (B2) |
| 21 | Confirm order | ref 19 | confirm dialog + queue button | IMPLEMENTED | `POST .../confirm` | `ui_test` | — |
| 22 | Assign specialist | ref 21 | `ui/specialist_picker.dart` | IMPLEMENTED | `GET /partner/specialists`, `POST .../assign` | `ui_test` | unlinked/inactive/off-shift specialists cannot be picked |
| 23 | Choose available specialist | ref 21 | same picker with availability states | IMPLEMENTED | same | `ui_test` | server remains arbiter (409 on conflict) |
| 24 | Confirm assignment / order accepted | refs 19/20 | picker result + status; ref 20 is a diptych export, not a screen | IMPLEMENTED | assign action | `ui_test` | — |
| 25 | Active-order detail | ref 24 | `ui/order_screen.dart` | IMPLEMENTED | partner order view | `ui_test` | timeline BLOCKED (B4) |
| 26 | Reassign specialist | ref 22 | picker from detail | IMPLEMENTED | assign action | `ui_test` | result returns to `assigned`; specialist must accept again |
| 27 | Specialist refusal handling | ref 23 (decline reasons) | plain decline confirmation | BLOCKED | decline takes no reason | `ui_test` (dialog only) | needs reason taxonomy (B3); Pro-decline returns order to `confirmed` server-side |
| 28 | Execution status control, estimates, photos, reschedule, cancel | refs 24–29, 31–32 | detail screen sections incl. `HistorySection` timeline | VERIFIED_ON_DEV | estimates/photos/reschedule/cancel + `GET /partner/booking-requests/{id}/events`, `GET /partner/disputes` (API 1.30.0) | `ui_test`, `mvp_batch_test`; `PartnerContractsApiTest`; tour capture run 49021967250 at `artifacts/screenshots/home-services/business/light/29-order-history.png` | timeline is a dated list, not a graphical stepper (kept deviation, server events are the source) |

## Section 4 — Services (plan 29–35 → refs 33–46)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 29 | My services list | ref 33 | `ui/services_screen.dart` with cover image | IMPLEMENTED | `GET /partner/services` (+`imageUrl`, combined API 1.35.0) | `services_test`; `ServiceDetailsApiTest` | cover URL is short-lived; null without storage |
| 30 | Search/filter services | refs 45–46 | categories browser with search + counts | IMPLEMENTED | `GET /partner/categories` + services | `business_screens_test` | category icons generic |
| 31 | Add service (category step) | ref 34 | `ServiceFormScreen` category field | IMPLEMENTED | `POST /partner/services` | `services_test` | single form, not a 5-step wizard |
| 32 | Add service (main info) | ref 35 | same form | IMPLEMENTED | same | `services_test` | — |
| 33 | Add service (price & options) | ref 36 | same form (integer KZT) | IMPLEMENTED | same | `services_test` | «тип услуги» has no backend field |
| 34 | Add service (photos) | ref 37 | `ui/service_photos.dart` on existing service: existing gallery + delete, session uploads deduped by revision | IMPLEMENTED | gallery reserve/PUT/confirm + `GET`/`DELETE /partner/services/{id}/gallery[/{imageId}]` (combined API 1.35.0) | `services_test`; `ServiceDetailsApiTest` | photos only after creation (no service id before); no unhide endpoint (re-upload instead); not yet deployed/captured |
| 35 | Review & publish / published / edit / deactivate | refs 38–44 | form + `ServicePublishedScreen` + deactivate sheet + order-counters card in the edit form | IMPLEMENTED | create/update/activate/deactivate + `GET /partner/services/{id}/stats` (combined API 1.38.0) | `services_test`; `PartnerContractsApiTest` | booking counters only — views/conversion/revenue are not tracked server-side and are never invented; moderation status has no backend field |

## Section 5 — Team (plan 36–43 → refs 47–56, 65–68)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 36 | Team list | ref 47 | `ui/team_screen.dart` | IMPLEMENTED | `GET /partner/specialists` | `ui_test` | — |
| 37 | Search/filter specialists | ref 47 | team list states | IMPLEMENTED (partial) | same | `ui_test` | by linked/active/shift badges, no text search field |
| 38 | Add specialist | ref 48 | `SpecialistForm` sheet (name) | IMPLEMENTED (partial) | `POST /partner/specialists` | `ui_test` | phone/specialization/employment-type fields BLOCKED (B9); invite BLOCKED (B13) |
| 39 | Specialist card | ref 49 | `ui/employee_screen.dart` | IMPLEMENTED (partial) | `GET/PUT /partner/specialists/{id}` + orders | `business_screens_test` | no phone/experience/rating (B9/B11) |
| 40 | Edit specialist | ref 50 | form sheet from profile | IMPLEMENTED | `PUT /partner/specialists/{id}` | `ui_test` | name/shift/employment only |
| 41 | Specializations / Pro linking status | refs 66–67 | linking card + activate confirmation | IMPLEMENTED (partial) | `linked` flag; Control links accounts | `business_screens_test` | Business never links/unlinks (Control-only by design) |
| 42 | Specialist schedule / availability | refs 51, 65 | `ui/specialist_schedule_screen.dart` + company schedule screen | IMPLEMENTED | `GET/PUT /partner/specialists/{id}/schedule` (API 1.42.0, V30 — B10 batch, deployed; tour capture run 49126560137) | `mvp_batch_test`, `PartnerContractsApiTest` | personal hours gate assignment only; slot grid unchanged |
| 43 | Activate/deactivate specialist | refs 56, 67 | profile toggle + confirmations | IMPLEMENTED | `PUT /partner/specialists/{id}` | `business_screens_test` | server refuses with live jobs (`409 has_live_jobs`) |

## Section 6 — Schedule (plan 44–48 → company schedule, no dedicated refs)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 44 | Company calendar | — (schedule screen) | `ui/schedule_screen.dart` | IMPLEMENTED | `GET/PUT /partner/schedule` | `ui_test` | weekday list, not month calendar |
| 45 | Day schedule | — | same screen | IMPLEMENTED | same | `ui_test` | — |
| 46 | Week schedule | — | same screen (7 days) | IMPLEMENTED | same | `ui_test` | narrowing affects future slots only (server) |
| 47 | Weekends / days off | — | day-off toggle per weekday | IMPLEMENTED | same | `ui_test` | no date-specific exceptions (B10 family) |
| 48 | Available intervals | — | server slot grid in reschedule sheet | IMPLEMENTED | `GET /services/{id}/slots` | `ui_test` | Asia/Almaty server-side |

## Section 7 — Clients & reviews (plan 49–51 → refs 54–55)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 49 | Client info within own orders | refs 18, 54 | order detail / employee orders (no identity by design) | IMPLEMENTED (partial) | partner order view | `ui_test` | consumer identity excluded by contract (B2); no CRM by design |
| 50 | Reviews list + details | ref 55 | **`ui/reviews_screen.dart` (this batch)**: completed orders → per-order review read, average+count from returned reviews only | IMPLEMENTED | `GET /partner/booking-requests/{id}/review` per order | `mvp_batch_test` | aggregate endpoint still absent (B11) — screen aggregates client-side over existing reads; nothing invented |
| 51 | Disputes view | refs 31–32 | `ui/disputes_screen.dart` list (profile entry) + per-order feedback section | VERIFIED_ON_DEV | `GET /partner/disputes?status=`, `GET .../{id}/disputes` (API 1.30.0) | `ui_test`, `mvp_batch_test`; `PartnerContractsApiTest`; tour capture run 49021967250 at `artifacts/screenshots/home-services/business/light/31-disputes.png` | Control decides disputes; partner reads only; status chips scroll horizontally in EN (minor) |

## Section 8 — Profile & settings (plan 52–66 → refs 63–64 + profile tab)

| Plan | Screen | Reference | Route / UI state | Status | API | Tests | Limitations |
|---|---|---|---|---|---|---|---|
| 52–53 | Representative profile / edit personal data | — | account card in profile tab | IMPLEMENTED (partial) | onboarding representative (draft flow) | `onboarding_flow_test` | approved representative has no edit endpoint |
| 54–57 | Company profile / contacts / address | refs 63–64 | company hub + `CompanyEditScreen` (B14 batch) | IMPLEMENTED | `GET/PUT /partner/profile` (API 1.36.0, V26; fallback `GET /business-onboarding`) | `company_profile_test`; `PartnerContractsApiTest` | legal fields read-only; deploy (DB V26 + image) still owed |
| 58 | App settings | — | profile tab | IMPLEMENTED | local `AppSettings` | `shell_test` | — |
| 59 | Notification settings | ref 64 row | notifications feed (read/read-marker) | IMPLEMENTED (partial) | partner notifications | `ui_test` | no per-type preferences contract |
| 60 | Language RU/KK/EN | — | segmented control | IMPLEMENTED | local | `ui_test`, `company_profile_test` | KK strings unreviewed by native speaker |
| 61 | Theme light/dark/system | — | segmented control; `businessLightTheme()/businessDarkTheme()` in `lib/app.dart` | IMPLEMENTED | local | `shell_test`; `mvp_batch_test` theme test | Business-only violet accent `#7025EF` (light) / `#C4B5FD` (dark) applied in the app theme only — the shared design tokens (indigo primary for all apps) are untouched; AA pairs asserted in the theme test |
| 62–64 | Security / Passkey / active sessions | ref 02 | browser auth fallback; in-app session restore/logout | BLOCKED (in-app) | Keycloak browser flow | `onboarding_sign_in_test` | no in-app passkey/device-management contract in `zangar_identity`; not faked |
| 65 | Help & support | — | support card in profile | IMPLEMENTED (partial) | — | `shell_test` | says honestly that support chat is not connected; no support-ticket contract for partner role |
| 66 | Sign-out confirmation | — | profile sign-out button | IMPLEMENTED | `IdentitySession` logout | `shell_test` | — |

## Section 9 — System states (plan 67–72 → UI states, no dedicated refs)

| Plan | State | Where | Status | Tests |
|---|---|---|---|---|
| 67 | No orders | `queue-empty` (`ZEmptyState`) | IMPLEMENTED | `ui_test` |
| 68 | No services added | services empty state | IMPLEMENTED | `services_test` |
| 69 | No specialists | team empty state | IMPLEMENTED | `ui_test` |
| 70 | No internet | `ZOfflineState` in queue/overview/reviews (**this batch**) | IMPLEMENTED | `mvp_batch_test` (queue) |
| 71 | Server error | `ZErrorState` with retry (all lists) | IMPLEMENTED | `ui_test`, `services_test` |
| 72 | Skeleton UI | `ZSkeleton` loading lists | IMPLEMENTED | `ui_test` |

## Open backend contracts (B1–B14, updated by the partner-contracts batch)

Closed in API 1.30.0: B4 partner timeline (`GET /partner/booking-requests/{id}/events`),
B6 partner disputes list (`GET /partner/disputes`), B12 price snapshot fields on the
partner view. Closed in combined API 1.35.0: B7 service gallery read side + soft-hide delete +
`Service.imageUrl` cover. Half-closed by deliberate privacy rule: B5 (initiator shipped, consumer
free-text reason stays consumer-only until an owner privacy decision). Closed in API
1.36.0 (V26): B14 partner profile edit. B3 decline reasons landed in parallel (PR #247).
Closed in API 1.37.0 except on-time percent: B11 specialist aggregates.
Still open: B1 decision deadline, B2 customer contact privacy,
B10 per-specialist schedule, B13 employee invite (incl. role semantics).
B8 half-closed in combined API 1.38.0 (booking counters only; views/conversion/revenue deliberately absent — never tracked server-side).
B9 closed except role/invite in combined API 1.39.0 (V28 phone; specialty/experience exposed).
Exact contracts in `docs/business/BUSINESS_IMPLEMENTATION_MATRIX.md`.

## Batch verification (2026-12-12, local; no DEV capture claimed)

- `flutter analyze --fatal-infos` in `apps/zangar_business`: **No issues found**.
- `flutter test`: **105 passed, 2 skipped** (pre-existing skips), including 10 tests in
  `test/mvp_batch_test.dart`, the services gallery load/delete cases in `services_test.dart`,
  and the company hub/edit cases in `company_profile_test.dart` (partner-profile fallback,
  edit-button callback, edit-screen save without legal fields).
- Backend: full `./gradlew --no-daemon test` **BUILD SUCCESSFUL** locally (Testcontainers
  PostgreSQL), including new `PartnerContractsApiTest` and `ContractDriftTest` at 197
  operations / API 1.30.0. No migration in this batch. **Not deployed to DEV yet** — the
  app degrades honestly on the old backend (history/disputes error states, no price line).
- DEV capture: run 49008256595 failed on emulator infra (`Failed to find ColorBuffer` +
  OTP request failure; diagnostic artifact 16631506503 shows the phone-entry screen, sign-in
  itself untouched by this change). After the capture-labels fix (PR #231), run 49009115434
  succeeded against main APK run 49007358421 (pre-accent). After the violet-accent PR #232
  (main `1f8295d`, Business app run 49010728687 success), attempt 49011694212 hit the same
  emulator renderer loss at the OTP request (diagnostic 16633305973, same phone-entry
  screen); retry **49012150430 succeeded**: real post-login light+dark dashboard with the
  `#7025EF` accent and fixture data (7 active / 7 completed / 3 services), artifact
  16632569998, committed under `artifacts/screenshots/home-services/business/`.
  Separate DEV APK (artifact `zangar-business-dev-apk` of run 49010728687, file
  `app-release.apk`): SHA-256 `2165a920792215b921ab89a1f19ba16cc09ecc1fbd55b199d7f63b21083b4752`.
- Not run: owner device acceptance, backend tests (no backend change in these batches),
  RU-locale capture, captures of any screen besides the dashboard.
