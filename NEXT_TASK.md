# Next task

## R3 — Refund and provider callbacks

PaymentsService 466 → 232 lines on 977be8f. PaymentWebhookService and PaymentRefundService
own separate transactional entry points. PaymentIntentRepository shares intent reads,
owner locking and events. FinanceController owns reports, settlement reads and commission rules. IntentView keeps its wire fields. Added consumer and business
refund denial assertions plus a zero-refunded balance check. SQL and annotations
compared by syntax tree. Gradle distribution refused locally. Require Home Services CI.

## Sign-in screens — shared phone field (Client, Business, Pro, Control)
- New shared `ZangarPhoneField` / `PhoneFieldController` in `packages/zangar_phone_signin`: KZ preselected, +7 shown, flag + chevron country picker (KZ/RU/KG/UZ), grouped national number, numeric keyboard, paste of +7/8/7 forms, caret-safe editing, E.164 output; continue button enabled only for a complete number. Business, Client, Pro and Control (DEV phone form) use it with per-app styling. Pro got the reference Z/roof mark and the bottom RU/KK/EN row; Client switcher is now the Business-style globe pill. OTP stays 6 digits; Keycloak flow untouched.
- Evidence (before/after, local headless captures, not device): `design/verification/{client,business,pro,control}/signin-shared-phone-*.png`. Kept deviations: disabled (empty-field) button state differs from the always-enabled reference button; app logos for Client/Business/Control are the existing brand assets (reference images differ slightly); Control reference is an e-mail/password mock, the production path stays the browser flow (ADR-009), the phone form shows on DEV only. Local: analyze clean and all tests pass in the package and all four apps. No status raised in matrices.

## Native Mobile Experience — task #4 clipboard helper
- `ZClipboard.copy` added to `zangar_design`; Pro job address now uses it. No new dependency. Local: analyze clean (zangar_design, zangar_pro, zangar_client), zangar_design 62 and zangar_pro 59 tests passed (26 skipped). Not done on purpose: new copy buttons (order number, promo, link) on owner-reference screens — each needs the design conformance loop; Control CSV export left as is. Not run: Android build, device check. Next: task #5 ExternalLauncher.

## R8 — Pro chrome

Split pro_chrome.dart (1090 lines) into a seven-line export surface and seven focused modules (max 314). Analyzer clean, 59 tests passed, 26 skipped.

## R8 — Pro schedule
- schedule_screen 1126 → 356, split into schedule_day_view / schedule_month_view / schedule_company_card / schedule_widgets; captures byte-identical (except the 8 known non-deterministic job-screen ones). Next: Pro pro_chrome (1090), jobs_screen (990), job_screen (954); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## Native Mobile Experience — task #3 haptics (Client)
- `ZHaptics` (selection/success/error) added to `zangar_design`, applied in Client checkout (validation error, order placed/failed) and favourite toggles (service details, search, home). No new dependency. Local: `flutter analyze` clean for zangar_design and zangar_client; zangar_design 58 tests and zangar_client 305 passed (24 skipped). Not run: Android build, device/iOS check. Next: Business, Pro, Control call sites; then task #4 clipboard.

## R7 — Company onboarding

Onboarding flow 1234 → 489 lines. Extracted step selection, localized options, shared logo, field rendering, application details and status panels. Submission, lifecycle and controller disposal stay in the flow. Analyzer clean, 16 onboarding tests passed, regular suite 134 passed with 64 skips.

## R8 — Pro dashboard
- dashboard_screen 1238 → 377, split into dashboard_cards / dashboard_notices / dashboard_summary / dashboard_states; captures byte-identical (except the 8 known non-deterministic job-screen ones). Next: Pro schedule_screen (1126), pro_chrome (1090), jobs_screen (990); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## Native Mobile Experience — Stage 0 audit and plan (docs only)
- Added docs/mobile/ZANGAR_NATIVE_MOBILE_EXPERIENCE_PLAN.md and NATIVE_CAPABILITIES_MATRIX.md (static audit of main aa2c285; no device/CI evidence, so no status above PARTIALLY_IMPLEMENTED). No code, dependencies or architecture changed.
- Findings: no `ios/` project in any app; release builds signed with the debug key; no crash reporting; accessibility device checks never done. Correction: the earlier "unused Pro location permissions" finding (S3) was wrong — Pro uses device GPS for the job route via `kunde_maps_sdk`; permissions stay.
- Next exact action after owner agrees the plan: task #1 is now only a verification of the SDK's location-permission flow; then task #2 (release signing; needs owner keystore). Owner decisions needed: Apple account/iOS start, keystore, links domain, crash-reporting provider.

## R8 — Pro profile
- profile_screen 1529 → 309, pages split into profile_* modules; profile captures byte-identical. Pro captures pro24/29/31/33 are non-deterministic between runs (time-dependent) and should be fixed before they are used as evidence. Next: Pro dashboard_screen (1238), schedule_screen (1126), pro_chrome (1090), jobs_screen (990); Business order_screen (1247); Control overview_screen (1120), finance_screen (1010).

## R9 — Control overview

Overview screen 1120 → 265 lines. OverviewData groups requests per refresh. KPI, latest orders, queue, charts and painters have independent modules. Added HTTP 401 and 403 tests for restricted fallback reads. Local analyzer clean, 11 focused tests passed, 108 regular tests passed and 66 skipped.

## R9 — Control orders
- OrdersScreen 1559 → 204 and order details split into tab widgets; captures byte-identical. Next in Control: overview_screen (1120), finance_screen (1010). Other large files: Pro profile_screen (1529) and dashboard_screen (1238), Business order_screen (1247).

## R7 — Employee details

Employee screen 1141 → 468 lines. Split order history, employment toggle and read-only cards. Unified specialist initials and localized working hours. Two new tests cover Cyrillic and supplementary code points, mixed hours, weekday ranges and gaps. Analyzer clean, 136 passed and 64 skipped.

## R2 — Control queries
- ControlQueries split out of BookingRepository (979 → 773). Verify Home Services CI. Next: offer catalog and problem-photo/draft SQL still in BookingRepository, then BookingService (659), Pro JobScreen (954), Control OrdersScreen (1559).

> Short handoff file. Sections older than 2026-12-19 (hardening part 1/2, FCM, CI review parts 1-3, Control/Client/Pro visual programmes, Beauty media) are archived verbatim in `docs/history/NEXT_TASK_ARCHIVE_2026-12-19.md`. Add new sections at the top; move old ones to the archive when this file passes ~150 lines.

## R11 — Pro test fixtures
- The standard suite and all 24 optional capture scenarios passed locally after extracting shared fixtures.

## R8 — Pro actions and completion

JobScreen 4346 → 954 lines. Isolated customer, action, decline, completion and report routes, status, progress, photos and detail cards. Analyzer clean, 59 passed, 26 skipped. Two opt-in capture runs passed all 24 scenarios. Next review the remaining state and action handlers. Track missed history tap separately.

## R8 — Pro job routes
- Extracted problem and reschedule routes. Two fixture comparison rounds recorded in design/verification/pro/MATRIX.md. Remaining JobScreen work is open.

## R2 — Checkout persistence

Moved owner-scoped drafts and problem photo SQL to CheckoutRepository. BookingRepository 773 to 685 lines. Weighted branches 256 unchanged, CC 353 to 356 including extracted replay validation. Compared SQL literals and annotations. Service transactions, advisory locking and idempotent attachment stay intact. CheckoutApiTest covers cross-owner and cross-tenant denial. Local Gradle download refused, require Home Services CI.

## R2 — Specialists and schedules

Verify Home Services CI for schedule ownership, invite acceptance, assignment and Control. Remaining catalog, events and partner data still live in BookingRepository.

## R2 — Dispute extraction
- Further extraction of estimate and photo workflows keeps the shared booking lock in BookingRepository. See the progress log for metrics.
- BookingAccess centralizes caller checks. Verify Home Services CI for dispute, tenant, contract and PostgreSQL scenarios. Remaining work in docs/engineering/REFACTORING_PROGRESS.md.

## R7–R10 — Localized resources
- All 5397 dictionary values preserved. App test counts and separate Business status-key issue are in docs/engineering/REFACTORING_PROGRESS.md.

## R3 — Settlement boundaries
- PaymentsService 729 → 466 lines. Ledger postings and transfer receipts use the caller transaction. Read-only reports moved to SettlementQueries. PR #681 merged as 64be1eb.

## R10 — Shared checkout widgets
- Component modules retain the checkout import path. Client checkout goldens and two rounds of P4 captures matched.

## R1 — Complexity and boundary checks

R0 parser thresholds and rollout are in docs/engineering/REFACTORING_PLAN.md. Added conditional Dart directives, part files, Identity and template boundary checks. Registry passed, 69 Python tests green. Manual scan on 13e8f9a produced 110 advisory observations with zero parser failures.

## R1 — Architecture Gate
- Local baseline 80 size flags and 59 cyclic edges. See docs/engineering/REFACTORING_PROGRESS.md. Next isolate Booking SQL under existing authorizations.

## R7 — Order navigation

Unified pending and detail routing using Order.canDecide. The incoming order receives its notifications builder. Explicit cyclic import edges 2 → 0 on 977be8f. Analyzer clean, 134 tests passed, 64 skipped. The pending-order test visits notifications and returns to the same order before acceptance.

## R7 — Service wizard

Separated all five steps, preserving parent ownership of validation, controllers, publish and uploads. 1114 to 362 lines, aggregate CC 119 and weighted branches 129 unchanged. Analyzer clean, 134 passed, 64 skipped.

## R7 — Service catalog and team

Service list 1336 → 351 lines. Team list 747 → 454. Separated editing, publication, visibility confirmation, offer and identity cards. Business cyclic import edges 10 → 2. Remaining cycle links notifications and incoming orders. Analyzer clean, 134 passed, 64 skipped. See Business matrix.

## R7 — Business order details

Extracted the order header, summary, specialist, cancellation, inline photos, confirmation and surface. Screen 1247 → 448 lines. Existing map injection and action exports retained. Analyzer clean, 134 tests passed and 64 skipped. Specialist card nesting flagged for review at depth four.

## R7 Business order presentation

Shared price, order and dispute presentation removes 30 of 40 Business cyclic import edges. Analyzer clean, 134 tests passed, 64 skipped. Team and navigation cycles remain.

## R4 — Beauty appointment boundaries
- AppointmentService 647 → 478 lines. Verify review moderation, specialist time off and tenant isolation in Beauty CI.

## R0 — Architecture inventory
- Baseline 188596a measured. See docs/engineering/REFACTORING_PROGRESS.md for gaps and next checks.

## R11 — Pro empty history

Repaired the off-screen hit in fixture 83. Assert tab hit-testing and localized empty titles. Two runs of 16 captures matched, only 83 changed from baseline. Analyzer clean, 59 passed, 26 skipped in the regular suite.

## R9 Control estimate tab

Extracted the estimate tab and shared display functions. Orders screen shrank from 1958 to 1559 lines. Removed both Control cycle edges. Analyzer clean, 102 tests passed, 66 skipped. Order detail still needs decomposition.

## R5 — Control Web
- Separated token checks from forwarding. Verify expired, wrong-client and decoder failure cases in Control CI.

## 2026-12-20 — Refactor: `ControlService` split out of `BookingService` (JVM verified by CI only)
- Pure move of the 18 control methods (create partner/specialist, link, order history, categories, services, performance, dashboard, clients, audit); `BookingControllers` now takes `ControlService`. No endpoint, role check, SQL or transaction semantics changed; contract and role-guard tests are the safety net. `BookingService.STATUSES` became package-private for reuse.

## R6 — Dispute and support threads

Thread screens 1230 → 264 lines. Extracted shared conversation view, composer with draft thumbnails, message bubble and dispute header. Controller lifetime and draft state stay in the conversation view. Analyzer clean, 13 thread tests passed, regular suite 305 passed and 24 skipped. Review the 238-line view build and depth four.

## R6 — Client imports

Client cyclic import edges 13 → 0. Extracted route names, logout and preference screens. Settings hub 528 → 191 lines. Analyzer clean, 295 passed, 24 skipped. Capture evidence in the Client matrix. Device verification pending.

## R6 — Client HTTP
- Extracted transport and thread requests. Local analyzer clean, 295 tests passed, 24 skipped. Further endpoint extraction remains.

## 2026-12-20 — STAFF disputes scoped
- STAFF sees disputes (list, thread, messages, photo URLs) only for bookings of their linked specialist; OWNER/MANAGER/VIEWER company-wide. `BookingAccess.readScope`, `DisputeRepository.partnerDisputesAll(partner, specialist, status)`. JVM verified by CI only.

## 2026-12-20 — ADR 015 backend: steps 1-6 merged to main (details: `docs/history/NEXT_TASK_ARCHIVE_2026-12-20.md`)
- Merged: #663/#664/#665 (roles, endpoint gating), #667 (access/members/role change, last-owner guard V52), #669 (invitations V53; `BusinessEntitlements.active` also grants `ROLE_business` to members who joined through an accepted invitation), #671 (audit V55 + Control `GET /api/v1/control/partners/{id}/member-audit`, runtime grants), #673 (V56 STAFF linked to one specialist, `BOOKINGS_READ_ALL`). JVM verified by CI only; nothing exercised on DEV.
- Done after: STAFF may request the masked customer call (`POST /partner/booking-requests/{id}/call`) only on a booking assigned to their linked specialist (`BOOKINGS_WRITE_ASSIGNED`); deciding, assigning, cancelling and rescheduling stay OWNER/MANAGER (STAFF act in the Pro app).
- Open: other STAFF writes (none planned); invitation SMS delivery (`delivery: "not_sent"`); Business app screens (members, invite, accept, role-aware menu); Control app audit screen; DEV check that an invited member's applicant token reaches `accept` and then gets `ROLE_business`.
- **Owner/ops:** re-run `ops/runtime-grants.sql` on DEV/PROD (grants for `partner_member_invite`, `partner_member_audit`) before deploying these migrations. Emulator-smoke is intermittently red on runners (adb/ColorBuffer/port 5554); passes on rerun. Next free migration: V57 (always re-check `origin/main` right before merge: duplicate V50 and V54 happened).

## 2026-12-20 — fix: duplicate Flyway V50 on main
- #663 (`V50__partner_member_role`) and #640 (`V50__provider_receipts`) both landed as V50; Home Services tests on `4e5d737` failed with `FlywayException` (CompositeMigrationResolver). `provider_receipts` renamed to `V51` (it was never applied anywhere; V50 role migration may already be on DEV). Next free migration: V52. Lesson: re-check the migration number right before merge.

## Open owner actions (as of 2026-12-20)

1. Import `.github/rulesets/main.json` so `main` is really protected and `ci-gate` is enforced (this sandbox cannot write rulesets: 403).
2. Decide on a Maven dependency mirror/cache: Maven Central answers 429 to GitHub runners for hours; retries only soften it. Home Services, Pro app and image builds on `main` were red from this on 2026-12-20. Adds a source of build dependencies, so owner-gated.
3. Java 25 (#605/#608): PRs change Docker stages to JDK 25 while `build.gradle` requires toolchain 21. Platform decision; `.github/dependabot.yml` now ignores Java majors.
4. Bucket lifecycle rule for unconfirmed/oversize uploads (Terraform) and set `ZANGAR_ENV=dev` on DEV Render before making Home Services/Beauty prod guards fail-safe.
5. Verify on DEV after deploy: one real FCM push (`firebase-admin` 9.12.0; `ZipException` root cause still unknown), one real photo upload per app (presigned PUT with signed `content-length`), Identity per-IP rate limit behind the Render edge (`X-Forwarded-For`).
6. Gradle dependency verification (`verification-metadata.xml`) needs a real dependency resolution; blocked here by the same Maven 429. Needs a CI job or an unthrottled network.

## 2026-12-20 — Business roles step 2b: bookings and disputes

- Role-aware `partner(subject, Permission)` now also guards: booking list, timeline, team/specialist/service stats, estimates, photos, photo URL, review (BOOKINGS_READ); confirm/decline, assign, call request, cancel, reschedule (BOOKINGS_WRITE: OWNER, MANAGER); dispute list, messages, photo URL (DISPUTES_READ: every role); posting a dispute message and requesting/confirming a dispute photo (DISPUTES_WRITE: OWNER, MANAGER). `ownPartnerDispute` takes the permission.
- STAFF is denied BOOKINGS_WRITE for now: "assigned bookings only" (BOOKINGS_WRITE_ASSIGNED) needs a link from a member to a specialist, which does not exist. Proposal (not built): optional `partner_member.specialist_id`; then STAFF may act on bookings assigned to that specialist.
- Left open on purpose: partner profile READ (app is not role-aware yet), Pro-side endpoints (they use the specialist, not the member role).
- Test: `BusinessRolesApiTest.bookingsAndDisputesFollowTheMemberRole`. NOT run locally; CI is the evidence.
- After this PR every partner endpoint except profile read is role-checked. Still not done: members list/role change, last-owner protection, invitations, audit, session `role`/`permissions`, app UI.

## 2026-12-20 — Business roles step 2a: offers, schedule, specialists, profile write

- `BookingService.partner(subject, Permission)` (role-aware, via `BookingRepository.membershipOf`) now guards: create/update/activate/deactivate offer (OFFERS_WRITE), list offers (OFFERS_READ), read schedule and specialists (SCHEDULE_READ), replace schedule, specialist schedule, create/invite/resend/update specialist (SCHEDULE_WRITE), update partner profile (PROFILE_WRITE: OWNER only). STAFF and VIEWER get 403 `insufficient_role` on writes; reads stay open to every role.
- Test: `BusinessRolesApiTest.offersAndScheduleFollowTheMemberRole`. NOT run locally (Maven 429); CI is the evidence.
- Deliberately left: profile READ stays open (the Business app loads it at start and is not role-aware yet; the matrix says STAFF/VIEWER get none once the app can handle it), booking decisions, assignment, cancel/reschedule, calls, estimates, photos, reviews, disputes and threads, team and service stats. Next: bookings/disputes (BOOKINGS_*, DISPUTES_*; STAFF only "assigned" bookings needs a specialist link per member, which does not exist yet).
- Still not done: members list/role change, last-owner protection, invitations, audit, session `role`/`permissions`, app UI.

## 2026-12-20 — ADR 015 accepted; Business roles step 1 (backend)

- Owner approved ADR 015 (matrix and one partner per subject as proposed).
- Step 1 in this PR: `V50__partner_member_role.sql` (`role` NOT NULL DEFAULT 'OWNER', CHECK of four roles, so all existing members keep full access); `security/PartnerRole`, `Permission`, `PartnerAccess` (default-deny matrix; `require` returns the caller's own partner or 403 `not_a_partner` / `insufficient_role`); `/partner/finance/summary` and `/partner/finance/report` now require `FINANCE_READ` (OWNER, MANAGER). Tests: `PartnerAccessTest` (whole matrix, no DB) and `BusinessRolesApiTest` (default role OWNER; MANAGER 200; STAFF/VIEWER 403 `insufficient_role`; no membership 403 `not_a_partner`; DB rejects an unknown role).
- NOT run locally (Maven 429, no Gradle); CI is the evidence.
- Not done yet: enforcement on the other partner endpoints (offers, schedule, specialists, booking decisions, disputes, profile), members list/role change and last-owner protection, invitations (phone-bound, single use), Control read-only view and audit table, `role`/`permissions` in the session payload, Business app screens. Until step 2 lands only finance is role-gated; every other partner endpoint still treats any member as OWNER.
- Next action: step 2 = remaining endpoint gating through `PartnerAccess.require`, one area per PR (offers/schedule, bookings/disputes, profile).

## 2026-12-20 — `main` health after the Dependabot merges and Maven 429

- Evidence: on `main` `91b3ba87` all path-triggered runs are green on attempt 1 (Home Services, Home Services Image, Business/Client/Control/Pro app, Architecture Gate, Secret Scan). The earlier red runs on `7ed7146`/`15d10dd` (Home Services, Pro app, Control app) were Maven Central 429 and an emulator start failure, not the merged bumps. So setup-gradle 6.5.0, cosign 4, setup-terraform 4, docker/login 4, setup-node 7 and the Gradle wrapper bumps have now run green in Home Services, Beauty, Identity and the apps. `Identity Image` and `Terraform` last ran green on earlier heads; the cosign/terraform/docker-login bumps are exercised only when those workflows run again.
- Maven Central still answers 429 to this sandbox, so local Gradle remains impossible; 429 comes in waves and clears within hours.
- Gradle dependency verification: not started, and I recommend the owner decides first. It needs a CI-generated `verification-metadata.xml` per project, and afterwards every Dependabot Gradle bump fails until its checksums are added, so it costs a regular chore (or a workflow that updates the file) in exchange for supply-chain integrity. Worth it for PROD readiness; not worth doing silently.

## 2026-12-20 — ADR 015 (Business roles) proposed

- `architecture/adr/015-business-roles.md`: roles OWNER/MANAGER/STAFF/VIEWER in `partner_member.role`, default-deny permission matrix, invitations bound to phone sign-in, `PartnerAccess` enforcement, audit, migration of existing members to OWNER. Status PROPOSED: no code, no migration. Needs owner approval (matrix and one-partner-per-subject are open choices).
- Next after approval: migration + `PartnerAccess` with table-driven tests, invitations, Control read-only view, Business app screens.

## 2026-12-20 — Security: Business RBAC and tenant isolation review (read-only, no code change)

- Platform roles: `@PreAuthorize` uses `ROLE_consumer` (73 endpoints), `ROLE_business` (58), `ROLE_pro` (35), `ROLE_control` (89) plus a few multi-role endpoints; `/api/v1/control/**` additionally requires the audience `zangar-control-api` (a token with only `zangar-api` never reaches Control). Everything else is `authenticated()`; anonymous access is limited to the guest catalog GETs, health, optional OpenAPI docs and the HMAC-signed payment webhook. `BusinessEntitlements.active` (ACTIVE application + partner membership) is wired into the JWT converter.
- Tenant isolation: the tenant is derived from the token subject (`partner(subject)` -> `partner_member`), never from a request parameter; a caller without a partner gets 403 `not_a_partner`; a foreign partner's resource looks like a missing one (`booking_not_found` and similar). Existing tests cover cross-tenant decisions, deactivating a foreign offer and `not_a_partner` (`BookingApiTest`, `ReviewDisputeApiTest`). Read by inspection; not re-run here (no Gradle).
- Gap versus the plan: there is NO role inside a business. `partner_member.subject` is the primary key (one person belongs to exactly one partner) and there is no owner/manager/staff column, so every member has full business access. Business RBAC (owner, manager, staff, read-only) is a design and migration task: members table with a role, invitations, per-endpoint permissions, Control visibility, audit trail, UI in the Business app. Not started; needs an ADR before code because it changes the Identity/partner contract.
- Observation: when `zangar.security.allowed-clients` is empty the `azp` check is skipped; the prod guard should be confirmed to require it (not verified in this review).
- Next: write the Business RBAC ADR (roles, permission matrix, migration of existing members to OWNER), then backend, then the Business app.

## 2026-12-20 — Security: logs, response headers, error handling, payment webhooks (read-only, no code change)

- Logs: grep of `log.*(phone|token|otp|code|email|secret|password|Authorization)` in Home Services, Beauty and Identity `sms-otp` found no log line that prints a phone, OTP, token or secret. Identity logs only fixed texts (`sms delivery failed`, "no phone, no code"); FCM logs error codes, HTTP status, app and action, not tokens. Beauty has none of these patterns.
- Errors: `GlobalExceptionHandler` (Home Services) never echoes the offending value (bodies contain addresses), maps unknown errors to `internal_error` without detail. Residual: `log.error("Unhandled error", e)` writes stack traces; a driver exception message could contain SQL parameters. Not changed; worth a log-scrubbing rule if logs ever leave the platform.
- Headers: neither service customises `http.headers(...)`, so Spring Security defaults apply (nosniff, frame deny, cache-control no-store on authenticated responses, HSTS on HTTPS). CSRF is disabled with stateless bearer auth, which is the intended setup. Not verified on a running service (no deploy from here); one `curl -I` against DEV would confirm, and HSTS also depends on the Render edge.
- Payment webhooks: signed `X-Zangar-Signature` (`t=<unix>,v1=HMAC-SHA256(secret, t.body)`), constant-time compare, timestamp tolerance, blank secret returns 503 `payment_webhook_not_configured`, unknown provider or `none` returns 404, replayed `eventId` is a no-op and a reused `eventId` with different data is rejected, amounts are checked against the stored intent. No real PSP adapter exists (no fake PSP), so this path has only been reviewed by reading plus existing tests.
- Next: run the header check on DEV after a deploy; consider a log-scrubbing rule for unhandled exceptions.

## 2026-12-20 — CI: DEV APK builds retry only proven infrastructure failures

- Evidence (log inspection of failed Flutter runs): no failure at `pub get`, so nothing was added there. DEV APK failures were either infrastructure (`Could not resolve all artifacts ... classpath`, 2026-12-16 and 12-19; corrupt NDK download `An error occurred while preparing SDK package NDK ... Error reading Zip content`, then `sdkmanager ... non-zero exit value 1`) or genuine (2026-12-18 `checkReleaseAarMetadata`, compileSdk 36 vs a plugin needing 37).
- Change: the "Build DEV APK" step of the Client, Business, Pro and Control app workflows runs `flutter build apk` through `scripts/ci/retry_infra.py` (3 attempts, 15 s pause). `retry_infra.py` also recognises the SDK-package signatures (`An error occurred while preparing SDK package`, `Error reading Zip content`, `Premature EOF`). Functional failures, such as the AAR-metadata error, are never retried.
- Verified: `tests/test_retry_infra.py` (3 new tests on real log snippets: network resolve and corrupt SDK retried, AAR metadata not); full `python -m unittest discover -s tests` passes locally; the four workflow YAMLs parse.
- NOT verified: a real APK build with an injected failure. Emulator boot failures (`Unable to connect to adb daemon`, SDK `Premature EOF` inside the reactivecircus emulator action) are not covered by this change.
- Next action: Gradle dependency verification for reproducibility; emulator-boot retries only on proven signatures.

## 2026-12-20 — CI: image builds retry only dependency-download failures

- Evidence: `Identity Image` (2026-12-19 22:30, `Could not resolve org.keycloak:keycloak-server-spi:26.8.3`) and `Home Services Image` (22:52, `Could not resolve ... spring-boot-buildpack-platform` / `Could not GET repo.maven.apache.org`) failed on `main` from Maven Central download errors, not from code; one re-run each went green. The Home Services/Beauty Dockerfiles had no retry; the Identity SPI stage retried 6x blindly, including failing tests.
- Change: the Gradle step of `services/home-services`, `services/beauty`, `templates/spring-service` and `platform/identity/keycloak` Dockerfiles now retries (max 6, pauses 30 s x attempt, about 7.5 min in total) only when the log matches a download/network failure and shows no test/compile failure; anything else fails at once. Same patterns as `scripts/ci/retry_infra.py`.
- Verified: `tests/test_dockerfile_gradle_retry.py` (6 tests) runs the real `RUN` line of each Dockerfile against a fake Gradle (download failure then success, test/compile failure never retried, functional wins over network text, unknown failure not retried, gives up after 6). Part of `python -m unittest discover -s tests` in `Architecture Gate`.
- NOT verified: a real `docker build` with an injected Maven failure (no Docker daemon here); CI image builds are the evidence. The 2026-12-18 `Identity Image` failure cause remains unknown.
- First CI run of this change: the loop retried (`dependency download failed, retry 1`) but Maven Central kept answering 429 for the whole 4-attempt window (~2 min), so `home-services` failed; the window was widened to 6 attempts (~7.5 min, the old Identity window). Persistent 429 from GitHub runners suggests a dependency mirror/cache is the real fix (owner decision: which mirror).
- Next action: Flutter `pub get` / emulator boot retries only for proven infrastructure signatures; Gradle dependency verification for reproducibility.

## 2026-12-19 — Dependabot triage and merges

- Merged on owner instruction (each with green `ci-gate` + all checks on its head, sha-pinned squash): 23 of 25 Dependabot PRs, among them Gradle wrapper 9.9.4 (3), `firebase-admin` 9.12.0 (Home Services, Beauty), `kc` 26.8.3, `springdoc` 3.3.0, `material_ui`, `cupertino_icons` 2.0, `cached_network_image` 4.x, `http` 1.7, and the Actions bumps (cache, attest-build-provenance, build-push-action, metadata-action).
- Two `main` builds went red after merges (Home Services Image: Maven download failure; Client app: corrupt NDK download). One re-run each went green; not caused by the bumps.
- NOT merged: #605/#608 (eclipse-temurin 21 -> 25 in Home Services/Beauty). The PR changes both Docker stages to JDK 25 while `build.gradle` requires toolchain 21, so the build fails. A Java major change is a platform decision (toolchain + CI JDK + runtime image + tests) and needs the owner. `.github/dependabot.yml` now ignores eclipse-temurin majors.
- #620 (upload-artifact 7): CI failed on a Maven download, re-run requested; merge only if green.
- NOT verified: `firebase-admin` 9.12.0 against real FCM (DEV deploy + one real push needed; the `ZipException` root cause is still unknown); Gradle 9.9.4 and the new Flutter majors on DEV devices.
- Owner actions still open: import `.github/rulesets/main.json`; decide on Java 25; bucket lifecycle rule for unconfirmed uploads (Terraform).

## 2026-12-19 — Security: presigned PUT now signs `content-length` (Home Services + Beauty)

- `S3PhotoStorage.prepareUpload` signs `content-length` (the announced `sizeBytes`) next to `content-type`, so the bucket refuses a body of another length instead of storing it and failing confirmation later. Verified by reading: all three app uploaders (Client, Pro, Business) already send an exact `Content-Length` (explicit or via `bodyBytes`).
- Tests added/updated in both services (signed headers include `content-length`; different announced size gives a different signature). NOT run locally (Maven Central 429, Gradle offline cache incomplete); CI is the evidence.
- Not covered: objects uploaded before this change, and a bucket lifecycle rule for unconfirmed objects (Terraform, owner-gated). Not verified against a real R2/S3 endpoint; first DEV photo upload after deploy must be checked.
- Next action: after merge and DEV deploy, run one real photo upload per app; then continue the security list (DEV realm/edge `X-Forwarded-For` check, dependency PRs from Dependabot).

ADR 013 accepted. Next verify model 2 migration, ledger, API compatibility and four apps. No deployment.

## 2026-12-20 - Marketing backend: approvals, referral, banners, consent/segments, push sender, attribution (main 4759452a)

- Merged with green CI on each head (one runner-infrastructure rerun where noted in the PR): #653 Approval Center (V47), #655 referral (V48), #661 banner schedule/campaign link (V49), #668 referral reward after successful payment (after-commit hook `MarketingPaymentHooks`), #670 consent + delivery preferences + segments (V54), #672 campaign push sender (V60, at-most-once ledger `mkt_push_send`), #680 first-party attribution (V61), #688 marketing scheduler (`zangar.marketing.scheduler-enabled`, default OFF; launches/completes campaigns by window, dispatches approved push), #689 A/B experiments (V62: deterministic stable assignment, create/start/stop, results with minimum-sample guard, no verdict while running, advisory only). Contract count 329. Also merged on request: #637, #640 (receipts migration renumbered).
- Rules kept: all marketing flags default OFF except campaigns/promos; consent is opt-in and never flag-gated; AI is advisory only; no real ad spend; no floats for money; texts for push only from the approved campaign creative.
- Blocked by an owner decision: applying a promo discount to the payment amount (platform-funded discount: commission basis, partner top-up leg, refund reversal in `PaymentsService.reverseSettlement`). `redeemOrder`/`reverseOrder` are NOT called from payments. See matrix row 4.3a.
- NOT done: app-side use of A/B assignment and Control UI for experiments, Flutter UI for consent/referral/promo/banners/Control Marketing Center (needs the design process: reference image, before/after screenshots), app-side attribution capture (Install Referrer), registering Android channel `zangar_marketing`, real AI providers (owner API key, never in Git), ad provider gateways (all external spend stays off), market intelligence, forecasting, CRM, SEO/GEO, E2E, independent audit, four separate DEV APKs, final report.
- Migration numbers: other agents also allocate Vxx; always re-check `ls db/migration | sort -V | tail` after merging main (collisions at V45, V50, V53, V55 happened). Open Dependabot PRs #608/#605 (JRE 25) are red and need a Java 25 toolchain decision.
- Not verified locally: Gradle/JUnit and Flutter (Maven Central unreachable); verified only by CI.
- Next action: owner decision on promo-discount settlement; then Flutter UI per the design process (consent, referral, promo, banners, Control Marketing Center, experiments).

## 2026-12-19 - Marketing & Growth + AI Marketing core merged (PR #641, main 684bd813)

- Merged (squash) after green CI on head df14ef80 (home-services, DEV APK after one runner-network rerun, ci-gate re-evaluated). CodeRabbit does not auto-review this repo (<10 stars), so no review findings exist, not "review passed".
- In main: V45 (campaigns, promos, redemptions, append-only ledger, events, flags), V46 (AI settings/run/usage, flag `marketing.ai` OFF), Control API (+26 operations, contract count 289), `marketing/ai` core (gateway, mock provider, autonomy policy, tool allow-list, injection guard), draft-only assistant `POST /api/v1/control/marketing/ai/plan` (mock only; `mock=true`).
- Docs: `docs/marketing/` (strategy, architecture, financial rules, security, events, provider setup, roadmap, matrices incl. AI_MARKETING_*), ADR 014. Matrices list every unbuilt area as "Not started".
- NOT done: payment hook (wait for finance PRs #637/#640, then apply discount + redeem/release/reverse), referral, banners CMS, segments, push consent, attribution, A/B, Approval Center (immutable approved params), real AI providers (needs owner API key, never in Git), creative studio, ad gateways, media buyer, all Flutter UI + design-process screenshots, E2E, independent audit, four DEV APKs + final report.
- Not verified locally: Gradle/JUnit and Flutter (Maven Central unreachable, Flutter absent); verified only by CI.
- Next action: Approval Center (V47: approval table, statuses DRAFT..EXPIRED, approved parameters immutable by trigger, Control approve/reject endpoints, policy check via AutonomyPolicy), then referral backend.

## 2026-12-19 - Marketing & Growth, stage 1 (P0 foundation + promo/campaign backend)

- Analysis: no marketing domain existed except the Home banner CMS (`home_banner`, Control screen). Open PRs #635-#637 (finance) edit `PaymentsService`, so the payment hook was deliberately NOT wired here.
- Decision (ADR 014): module inside Home Services (`com.zangar.homeservices.marketing`, tables `mkt_*`, migration V45), extractable later; no new service.
- Added: campaign lifecycle + approval + history, promo codes (server-side maths, funding split, limits, budget, locked reservation, append-only ledger), event catalog (22 events) + ingest, backend feature flags, Control API `/api/v1/control/marketing/**`, consumer API `/api/v1/me/marketing/**`, OpenAPI (22 new operations, contract test count 259 -> 281), runtime grants, docs in `docs/marketing/`.
- Verified locally: V1..V45 apply on PostgreSQL 16; promo SQL paths, ledger trigger, budget CHECK, live-order unique index checked by hand; pure domain classes compiled and run with javac. NOT verified locally: Gradle build and JUnit (Maven Central unreachable), Flutter. CI is the first run of `MarketingApiTest` / `MarketingDomainTest`.
- Not done (see docs/marketing/MARKETING_IMPLEMENTATION_MATRIX.md): payment hook (discount into payment amount, redeem/reverse), all Flutter UI (Control Marketing Center, Client promo/referral, Business promotions, Pro), referral, segments, marketing push, attribution, A/B, budgets auto-stop, ZANGAR Ads, providers. No screens changed, so no screenshots exist.
- Exact next action: merge when CI is green; if V43/V44 (PR #636) land first nothing changes, if V45 lands first #636 needs out-of-order care. Then (1) after #635-#637 merge, wire `PromoService.redeemOrder/releaseOrder/reverseOrder` and the discounted amount into `PaymentsService`; (2) Control Marketing Center UI (overview, campaigns, promos) following the design process in AGENTS.md; (3) Client promo field at checkout.

## 2026-12-19 — Security: Identity OTP review (read-only, no code change)

Read `platform/identity/sms-otp` (OtpConfig, OtpService, callers) and `identity-dev/main.tf`; no runtime test.
- OK: 6-digit code, TTL 120 s, resend cooldown 60 s, max 5 attempts (code dies at the limit), 5 sends/phone/hour, 20 sends/IP/hour, all values bounded; phone/IP identifiers are HMAC-hashed with a pepper in the store; verification takes the record atomically (single use), compares in constant time (`MessageDigest.isEqual`), and a stale record cannot overwrite a newer code.
- Open risk (UNVERIFIED): the per-IP limit uses Keycloak `getRemoteAddr()`, and DEV sets `KC_PROXY_HEADERS=xforwarded`. If the Render edge does not overwrite a client-supplied `X-Forwarded-For`, an attacker can rotate the IP and bypass the per-IP limit (the per-phone limit still holds); if it is not honoured, all users share one bucket. Needs a check against the real DEV edge, not done here.
- Realm clients (read from `keycloak/realms`): the 4 app clients are public, authorization-code only, PKCE S256, direct-access (password) grant OFF, implicit OFF; redirect URIs are exact custom schemes per environment (no wildcards); `zangar-api-admin` is service-account only with no redirects; realm has brute-force protection (5 failures), self-registration OFF in the realm (phone registration is controlled by `otp.allow.registration`), `sslRequired=external` on DEV. The confidential web client `zangar-control-web` is provisioned by `scripts/control/web_identity.py`: confidential (client-secret), one exact redirect URI, PKCE S256 enforced, and the script fails on drift of flow flags/redirects/PKCE; the secret is synced to the environment, not stored in Git.
- Upload/S3 (Home Services `booking/S3PhotoStorage`, `PhotoStorageConfig`; read only): provider defaults to `none` -> `503 storage_not_configured` (never faked); private bucket; presigned PUT with TTL bounded 30 s..15 min and signed `content-type`; confirmation checks object size via HEAD and sniffs the first bytes against the announced image type; storage failures are 503, never "uploaded".
- Gap found (not fixed, needs a decision): the presigned PUT signs only `content-type`, not `content-length`, so a client can upload more bytes than announced. Confirmation then fails (size mismatch) but the object stays in the bucket. Impact is bounded (authenticated users, short TTL) and cost-only; mitigation is a bucket lifecycle rule for unconfirmed/oversize objects (Terraform-managed, owner-gated) and/or signing `content-length` in `SigV4.presignQuery`. Beauty has the same code.
- Not reviewed: the live DEV realm and bucket (only repo definitions were read).
- Next action: decide on signing `content-length` (small code change in both services) and add the lifecycle rule via Terraform.

## 2026-12-19 — Security: Control BFF review (read-only, no code change)

Reviewed `apps/zangar_control/bff` (ControlGateway, ControlWeb, application.properties) by reading code; not a pentest, no runtime test.
- Auth: confidential client, PKCE required, `__Host-` session cookie (Secure, HttpOnly, SameSite=Lax, 30 min). Token re-validated per request: signature/issuer, `typ=Bearer`, `azp=zangar-control-web`, audiences `zangar-api`+`zangar-control-api`, role `control`, subject equals principal. Any failure -> 403.
- Proxy: path allow-list regex (no dots or `%`, so no traversal/encoded bypass), redirects never followed (3xx -> 502), 1 MiB body cap, JSON-only bodies, only 3 request headers forwarded, `no-store` responses, CSRF token on session endpoint.
- Logging: no log statements in the BFF; request details and error messages/stack traces disabled. No PII/token logging found.
- Not verified: HSTS/security headers behind the Render proxy, rate limiting on the BFF, behaviour under real load.
- Next action: dependency vulnerability results will arrive as Dependabot PRs; then review Identity (rate limiting, mass registration, realm clients) and upload/S3 policy.

## 2026-12-19 — Security: dependency update coverage (Dependabot)

- `.github/dependabot.yml` now covers Gradle (Home Services, Beauty, identity sms-otp, Control BFF), pub (4 apps) and Docker (Home Services, Beauty, Keycloak) in addition to GitHub Actions. Updates arrive as PRs and pass `ci-gate`.
- Verified: the file parses (12 update entries). NOT verified: that GitHub accepts every directory (visible in the Dependabot tab after merge).
- Deliberately NOT done: `ZANGAR_ENV` fail-safe for Home Services/Beauty. It needs `ZANGAR_ENV=dev` set in the DEV Render environment first, which is an owner/Terraform-gated change; the `prod` profile guard (#601/#602) remains opt-in.
- Owner action still required: import `.github/rulesets/main.json` so `main` is protected.
- Next action: review Control BFF (`apps/zangar_control/bff`) auth and logging for PII.
