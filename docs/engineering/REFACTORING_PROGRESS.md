# Verified progress

## R11 — Restore Pro order captures

Both opt-in Stitch tests failed on 057c718 because the shell starts outside Orders. Open the Orders tab, use the job back key and assert detail navigation in both themes. Both scenarios now pass and produce all six expected PNGs. Test file 94 → 106 lines, no production changes or golden updates. Analyzer clean.

## R6 — Client saved addresses

Moved the saved address model and HTTP contract out of the shell. HttpAddressApi uses the existing authorized transport. Cache and PUT share one field mapping, with the ID retained only in cache and URL. HttpBackend 769 → 747 lines, address_book.dart 207 → 150, new modules 74 and 39 lines. Estimated CC 162 → 165 including delegations, weighted branches 70 → 69. Analyzer and 56 tests passed, including three new cases for denied access and payload parity. Gate reports 27 size exceptions, zero cycles and zero boundary violations. Continue reducing HttpBackend by feature.

## R8 — Isolate Pro job transport, support and photos

Jobs API 737 → 391 lines. Extracted the contract, authenticated transport, photo operations and support requests. Disputes and support share message reads and writes. Preserved all 28 HTTP method and route pairs, payment fields, response handling and notification read semantics. Size exceptions 27 → 26, cycles and boundary violations zero. Estimated CC 68 → 85 including delegation, weighted branches 29 → 28. Four new tests cover denial across 13 operations, message retries and idempotent creation. Analyzer clean. In isolation 389 passed with two pre-existing opt-in capture failures reproduced on 057c718. With #953 all 391 passed and six Pro captures matched byte for byte.

## R10 — Separate Home and service detail widgets

Split Home (422 lines) and service details (439) by responsibility behind compatible exports. Largest module 258 lines. Shared the favorite token and retained the 48 dp touch targets from #889. Estimated CC 73 → 73 and weighted branches 47 → 47. Four repeated windows contain punctuation only. Both analyzers clean, 66 design tests including goldens and 51 Client tests including accessibility passed. All 16 Client captures match byte for byte on 0c4a957. No golden updates.

## R9 — Control section navigation

One ordered enum now holds the 14 sidebar keys, labels and icons. Mobile selection filters the four primary sections once. Existing screen access checks and navigator indices are preserved. control_shell.dart 799 → 632 lines, control_section.dart 93. Estimated CC 44 → 47, weighted branches 31 → 32, repeated windows 4 → 4. Analyzer clean. 21 tests passed including two new tests for unique entries and all eight capability combinations, back navigation and the desktop 403 golden. All ten capture tests passed with byte-identical PNGs. Sidebar presentation remains in the shell.

## Measured checkpoint at f1fc5b7

Compared R0 (188596a) with f1fc5b7 using scripts/refactoring_metrics.py. Tracked files 2052 → 2290. Zero Java or Dart parse errors. Maxima and counts above 1000 exclude test directories. Other columns include tests and parallel feature work.

| Language | Files | Max lines | Over 1000 | CC estimate | Weighted branches | Repeated 10-line windows |
|---|---:|---:|---:|---:|---:|---:|
| Java | 290 → 329 | 1594 → 773 | 2 → 0 | 5430 → 5688 | 3706 → 3944 | 2030 → 2064 |
| Dart | 404 → 580 | 4988 → 1010 | 19 → 1 | 11342 → 11497 | 9450 → 9515 | 3119 → 3036 |

The aggregate CC estimate counts method bodies as well as decisions. For changed production files only, including extracted modules, #715 increased CC 147 → 162 with weighted branches steady at 143. #720 decreased CC 218 → 208 and weighted branches 202 → 191. #722 and #723 kept both measures unchanged. These are per-merge comparisons with the first parent. They do not establish a repository-wide complexity reduction.

The remaining production file above 1000 lines is Control finance. Outstanding test files above 800 are Business ui_test.dart, design_capture_test.dart and mvp_batch_test.dart. Release validation remains open.

## R10 — Separate phone input parsing, editing and flag rendering

Reduced phone_field.dart from 379 to 177 lines. Pure country and number rules no longer import Flutter. The formatter and controller retain private state in one module. Public imports, dial rules, OTP and authentication flow are unchanged. Estimated CC 67 → 67, weighted branches 87 → 87 and repeated windows 0 → 0. Analyzer clean and 24 tests passed with the committed lockfile. Both Client shell tests passed and 16 light and dark captures matched byte for byte.

## R4 — Beauty appointment scope

Moved single-appointment reads to AppointmentReadRepository. Only three factories can construct AppointmentScope for consumer, partner and specialist. Updates still use the same bound predicates and transactional entry points. Added negative read and cancel assertions for a second consumer and verified the expected pending state in the owner assertion. AppointmentService 434 → 400 lines. Estimated cyclomatic sum 78 → 81, weighted score unchanged at 38. Integration validation pending CI.

## R6 — Isolate Client catalog search requests

Moved three search queries into CatalogSearchQueries (49 lines) using the existing authorized transport. HttpBackend 795 → 769 lines. Preserved URL order, pagination, filters and shared favorite writes. Weighted branches 40 → 40, estimated CC 123 → 127 including delegation and the shared GET method. Extracted a shared denial fixture and added two tests covering 401 and 403 with correlation IDs across all tabs. Analyzer clean and 46 tests passed across search, security, backend and favorites.
## R4 — Beauty appointment reads

Moved consumer, partner, Pro and Control appointment lists, Control detail and idempotency lookup to AppointmentReadRepository (83 lines). AppointmentService 478 to 434 lines. CC estimate 72 to 78, weighted branches unchanged at 38. SQL literals and transaction annotations preserved. Added AppointmentApiTest assertions for owners and unrelated consumers and partners. JVM checks require CI because local Gradle distribution downloads fail.

## R3 — Refund and provider callbacks

PaymentsService 466 → 232 lines on 977be8f. PaymentWebhookService and PaymentRefundService
own separate transactional entry points. PaymentIntentRepository shares intent reads,
owner locking and events. FinanceController owns reports, settlement reads and commission rules. IntentView keeps its wire fields. Added consumer and business
refund denial assertions plus a zero-refunded balance check. SQL and annotations
compared by syntax tree. Gradle distribution refused locally. Require Home Services CI.

## R8 — Job details

Job screen 954 to 475 lines. Five standalone components for cancellation, route preview, estimate, final report and actions. CC 103 to 107, weighted 128 to 104. Analyzer clean. 59 tests passed before #733 and 61 after integration, 26 skipped. Compared 120 screenshots twice and again after integrating #733. Only eight clock displays changed per round.

## R8 — Pro job list

jobs_screen.dart 990 to 431 lines. Shared status rules for segment counts and filtering. Separate list, sorting and filter screen. CC 108 to 103, weighted 112 to 105, repeated windows 8 to 4. Analyzer clean, 61 passed and 26 skipped including two new passing filter tests.

## R8 — Pro chrome

Split pro_chrome.dart (1090 lines) into a seven-line export surface and seven focused modules (max 314). Analyzer clean, 59 tests passed, 26 skipped.

## R8 — Pro schedule

schedule_screen 1126 → 356 lines. Day timeline (ref 57), month grid with legend (ref 56) and the read-only company schedule card became stateless widgets (schedule_day_view, schedule_month_view, schedule_company_card) driven by callbacks; chips, mode switch and day row plus the scheduleDay/jobsOnDay helpers moved to schedule_widgets. The screen keeps loading, selection state, week view and the availability sheet. Keys unchanged. Largest new module 333 lines. Analyzer clean, 59 passed, 26 opt-in skipped. design_shots (schedule tab captures in shell_captures and completion_captures included): 111 of 119 byte-identical to a fresh baseline in two rounds; the other 8 (pro24, pro29, pro31, pro33 light and dark) are non-deterministic on unchanged code. Local Flutter 3.50.1.

## R7 — Dispute detail panels

Separated dispute facts, header and resolution, tabs, messages, photo display and composer. The screen retains sending, upload state, authorization-aware requests and signed URL caching. Focus after a tab change now checks that the screen is still mounted on the thread. Screen 826 → 463 lines. Estimated cyclomatic sum 104 → 110 and weighted score 87 → 94. One repeated ten-line window is widget delimiters and build setup. Analyzer and three dispute tests passed. The detail capture matched byte for byte. No golden updates.

## R7 — Company onboarding

Onboarding flow 1234 → 489 lines. Extracted step selection, localized options, shared logo, field rendering, application details and status panels. Submission, lifecycle and controller disposal stay in the flow. Analyzer clean, 16 onboarding tests passed, regular suite 134 passed with 64 skips.

## R8 — Pro dashboard

dashboard_screen 1238 → 377 lines. Cards (new-job banner, unavailable block, next job, assigned card), the day summary (DashboardDay counters, header, tiles) and the loading, offline, deactivated, waiting and linked-success states moved into dashboard_cards, dashboard_summary and dashboard_states. Screen keys unchanged (each state widget owns its key). Largest new module 546 lines. Analyzer clean, 59 passed, 26 opt-in skipped. Of 119 design_shots captures, 111 matched byte for byte in two runs; the other 8 (pro24, pro29, pro31, pro33 light and dark) are non-deterministic on unchanged code. Local Flutter 3.50.1.

## R8 — Pro profile

profile_screen 1529 → 309 lines. Moved the identity band, verified pill, menu widgets, language/theme/about/sign-out sheets and the company, personal data, specialization, security (passkey, devices) and help pages into profile_* modules; company, data and specialization share one profile loader (ProfileMeScreen) instead of three copies. Largest new module 268 lines. Analyzer clean, 59 passed, 26 opt-in skipped. Of 119 design_shots captures, 111 matched byte for byte in two runs, including every profile page (pro66–pro80, passkey, devices, help, sign-out). The other 8 (pro24, pro29, pro31, pro33 light and dark, job screens) differ between runs even on unchanged code, so they are not evidence either way. Local Flutter 3.50.1.

## R6 — Client support screens

Extracted creation, appeals, FAQ, attachment picker and shared presentation from the Client support hub. Preserved all public screen imports. Hub 847 → 163 lines. Largest extracted file 293. Estimated cyclomatic sum 61 → 64, weighted 37 → 38. Preserved the unsaved form guard from b1daca2 and added a cancel and discard regression. Before the refresh, 34 focused tests passed. Nine P7 screenshots matched byte for byte. The first opt-in suite exposed two broken captures on main. With the independent test fix in #765, all 16 light and dark captures match before and after. No golden updates.
## R6 — Client account security

HttpSecurityApi reuses BookingTransport for five authenticated operations and keeps the HttpBackend facade. Added 401 and 403 propagation tests for all five operations. No authentication or retry policy changes. HttpBackend 829 → 819 lines. Estimated cyclomatic sum 131 → 138 including forwarding methods, weighted score unchanged at 40. Flutter analyzer and all ten security tests passed locally.

## R6 — Client support and notifications

Extracted HttpSupportApi and HttpNotificationsApi behind the existing HttpBackend facade. Both reuse BookingTransport and the same wall time parser as slot and order responses. HttpBackend 878 → 829 lines. Estimated cyclomatic sum 138 → 142 including forwarding methods, weighted score unchanged at 46. Analyzer clean and nine focused tests passed, including two new wall time regressions. No widget or golden changes.

## R10 — Client order localization

Split order copy into list, payment, history, changes, estimate and review resources. The existing const map remains the public entry point. Largest file 826 → 221 lines. Dart JSON equality verified the exact content and order of 270 entries per locale across ru, kk and en. Two new tests guard keys and parameter names. The initial 57 order tests, including goldens, passed before synchronizing with b1daca2. Recheck in CI.

## R6 — Client payment transport

Payment requests now use HttpPaymentsApi over the existing authenticated BookingTransport. HttpBackend 915 to 878 lines, CC 141 to 149 including compatibility methods, weighted 50 unchanged. Added five tests covering denied access, missing payments and retry keys. Analyzer clean, 11 payment tests passed, full Client 310 passed and 24 skipped.

## R9 — Analytics data loading

AnalyticsSample now loads the required orders and optional datasets in the existing order. The screen replaces the sample on success and clears it on 401/403. Three new widget tests cover 401, 403 and 503 refresh responses. Analyzer and four analytics tests passed. All six opt-in analytics screenshots matched byte for byte. AnalyticsScreen 837 → 769 lines. Estimated cyclomatic sum 88 → 86 and weighted score 84 → 75.

## R9 — Finance presentation

Split finance_screen.dart from 1010 to 328 lines. Payment and payout lists share table cells. Separate settlement details, accrual and CSV dialogs. CC 116 to 115, weighted branches 101 unchanged. Analyzer clean, 108 passed, 66 skipped. All nine finance-related captures matched twice.

## R9 — Support queue

support_queue_screen.dart 940 to 260 lines. Separate adaptive request list and reply screen, preserving existing exports. CC 87 to 88, weighted 79 to 77. Analyzer clean, 108 tests passed and 66 skipped. Queue and reply captures identical twice.

## R9 — Control overview

Overview screen 1120 → 265 lines. OverviewData groups requests per refresh. KPI, latest orders, queue, charts and painters have independent modules. Added HTTP 401 and 403 tests for restricted fallback reads. Local analyzer clean, 11 focused tests passed, 108 regular tests passed and 66 skipped.

## R9 — Control orders

OrdersScreen 1559 → 204 lines; OrderDetailScreen moved out with its tabs. New modules: orders_segments (pure filters and counts), orders_kpi_strip, orders_list_views (map, cards, table), order_detail_screen, order_overview_tab, order_stepper, order_detail_tabs, order_payment_tab, order_parts, control_order_map. Largest new module 381 lines. Public imports of orders_screen.dart unchanged. Analyzer clean, 102 passed and 66 opt-in skipped, plus 4 new segment tests. All 61 design_shots_test captures matched the pre-change captures byte for byte in two runs (orders list, map, details and every tab included). Local Flutter 3.50.1.

## R7 — Employee activity

Employee activity 951 to 491 lines. Shared specialist initials, schedule and duration formatting. Group orders once per successful load and calculate merged intervals once per selected day. CC 185 to 166, weighted 216 to 184. Added four tests. Analyzer clean, 140 passed, 64 skipped. Month and week snapshots matched twice.

## R7 — Employee details

Employee screen 1141 → 468 lines. Split order history, employment toggle and read-only cards. Unified specialist initials and localized working hours. Two new tests cover Cyrillic and supplementary code points, mixed hours, weekday ranges and gaps. Analyzer clean, 136 passed and 64 skipped.

## R2 — Control review moderation

ServiceCatalogController 421 to 294 lines. ControlReviewController (151) owns moderation, including the locked publication update and audit insert. CC 76 to 77, weighted 106 unchanged. Compared annotation, method name and literal multisets. Only the additional controller annotation differs. Added consumer denial checks for detail and publication. JVM checks require CI.

## R2 — Offer catalog

Moved public, partner and Control catalog handlers to OfferCatalogController, OfferCatalogService and OfferCatalogRepository. OfferHours resolves defaults once per write and checks that at least one slot fits. Booking-time offer snapshots stay in BookingRepository. BookingService 504 → 439 lines, BookingRepository 507 → 376, BookingControllers 322 → 258. Estimated cyclomatic sum 328 → 324 and weighted score 208 → 199. Two new tests cover defaults and the one-slot boundary. Existing edit, tenant, permission and schedule lock tests run in CI.

## R2 — Control queries

BookingRepository 979 → 773 lines. Read-only Control queries (catalog, companies, customers, order history, audit, performance, dashboard) moved verbatim into ControlQueries; ControlService is the only caller. Removed the unused partners() method. SQL and API unchanged. Local compile blocked by Maven Central 429, so verification is Home Services CI only.

## R5 first slice

ControlAccess shares verified claims checks across the session and proxy routes.
Added rejection cases for expiry, wrong authorized party and decoder failure.
Both local Python identity configuration tests passed. Spring tests pending CI.
Keycloak native grants and OTP flows remain unchanged.

- R0 baseline at 188596a. No open PRs returned at initial search. Architecture Gate
  and Secret Scan passed on main, Home Services jobs were running at inspection.
  File and syntax measurements complete. Dependency cycles, unused code,
  coverage evidence and scenario-level review remain open.
- R2–R12 pending. No runtime, API, schema or visual changes in the inventory.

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

## R4 first slice

Extracted AppointmentReviewService and SpecialistTimeOffService from AppointmentService
(647 → 478 lines). Unified the duplicate partner-scoped specialist check.
Method and literal comparison identified only that expected deduplication and
new helper methods and bean annotations. Beauty integration CI pending.

## R1 — Versioned migration history

Protect all 66 versioned SQL migrations in deployed service source trees against edits, deletions and renames relative to the base. New versions remain allowed. Repeatable SQL, test resources and templates are excluded from this immutability check. No SQL changed. Architecture tests 69 to 71, all passed locally.

## R1 — Iterative cycle detection

Replaced a recursive search per edge with iterative strongly connected components in O(V + E). The previous gate hit RecursionError on a synthetic chain of 1500 imports. Two new tests cover depth and one-way bridges between cycles. All 73 Python tests passed. Exact parity with the previous gate on 4096 directed four-node graphs, R0 (139 findings including 59 cycle edges) and b1daca2 (44 size findings and zero cycle or boundary findings). At b1daca2 the inventory covered 3000 files including 360 Java and 660 Dart. Production maxima were 439 and 847 lines respectively. No Java or Dart parser errors.

## R1 — Complexity and boundary checks

R0 parser thresholds and rollout are in docs/engineering/REFACTORING_PLAN.md. Added conditional Dart directives, part files, Identity and template boundary checks. Registry passed, 69 Python tests green. Manual scan on 13e8f9a produced 110 advisory observations with zero parser failures.

## R1

R0 merged in #677 (fc6910b). Architecture Gate compares the checked-out tree with
the PR base or push before SHA. Manual runs without a base report counts and
still reject duplicate Flyway versions. Local tests passed (64).
Initial review thresholds flag 80 files. Import graph has 59 cyclic edges
(Business 40, Client 13, Pro 4, Control 2) and zero detected inbound violations
to other apps or services. Count edges, not distinct cycles.

## R6 — Dispute and support threads

Thread screens 1230 → 264 lines. Extracted shared conversation view, composer with draft thumbnails, message bubble and dispute header. Controller lifetime and draft state stay in the conversation view. Analyzer clean, 13 thread tests passed, regular suite 305 passed and 24 skipped. Review the 238-line view build and depth four.

## R6 — Client imports

Client cyclic import edges 13 → 0. Extracted route names, logout and preference screens. Settings hub 528 → 191 lines. Analyzer clean, 295 passed, 24 skipped. Capture evidence in the Client matrix. Device verification pending.

## R10 shared checkout widgets

Split checkout_components.dart (1764 lines) into a compatible export library
and twelve widget modules (maximum 245 lines). The pinned design package
analyzer and 55 tests passed. Client checkout passed both theme goldens and
all five P4 captures matched byte for byte in two runs. See the Client matrix.

## R6 first slice

HttpBackend 963 → 915 lines. BookingTransport owns error decoding and timeout.
HttpThreadsApi handles ticket and thread requests. HttpBackend preserves the
public surface. Local Flutter 3.50.1 analysis passed with fatal infos and all
295 enabled tests passed including checkout goldens. 24 skipped.

### R1 limitations

Scope is static direct imports and exports using repository package names and
Java types matching filenames. Same-package references, conditional URI variants,
reflection, generated bindings and runtime injection need separate analysis.
Filename suffixes select the review thresholds, with 500 as fallback.
Keep Dart analyzer checks. Java unused-code and complexity gates remain open.

## R2 first slice

R1 merged in #678 (1cbd782). Extracted dispute SQL (237 lines), use cases
(299) and shared BookingAccess (61). BookingRepository 1594 → 1377 lines,
BookingService 1299 → 994. Existing partner, specialist, Control, consumer and
photo tests retained. Gradle distribution download refused locally. JVM checks
require Actions. Booking lifecycle and other SQL boundaries remain pending.

## R2 — Booking membership

Reuse PartnerAccess.membership for five lookups across booking access, lifecycle and masked calls. Removed one SQL copy and five repeated 403 mappings. Role decisions and assigned-only predicates remain at their original call sites. Estimated cyclomatic sum 263 → 263 and weighted score 195 → 195. Tenant and role regressions require Home Services CI.

## R2 — Mediated call sessions

Separated masked call requests for partners and Pro from Booking. BookingService 613 to 578 lines, BookingRepository 566 to 541 and BookingControllers 345 to 334. CC 314 to 317, weighted 191 unchanged. Verified existing SQL, annotations, expiry and session reuse. PartnerMembersApiTest, PartnerContractsApiTest and ProWorkspaceApiTest retain assignment, role and tenant restrictions. JVM checks in CI.

## R2 — Support photo access

Split support photo storage and owner checks from SupportService (436 to 310 lines). Reused post-commit cleanup and shared the uploaded-photo query after distinct access checks. Weighted branches 209 unchanged, CC 303 to 307 across touched production files. Added foreign confirmation and Control photo denial assertions. Architecture checks passed. Gradle download refused locally, JVM tests require CI.

## R2 — Booking audit events

BookingEventRepository owns timeline reads, cancellation attribution and lifecycle event inserts. Shared consumer ownership lookup and post-commit cleanup for checkout, dispute and review uploads. BookingRepository 596 to 566, BookingService 619 to 613. CC 506 unchanged, weighted 354 to 350, repeated windows 6 to 0. Added synchronization callback tests for rollback, commit and no transaction. SQL literals unchanged. Require JVM and PostgreSQL CI.

## R2 — Checkout persistence

Moved owner-scoped drafts and problem photo SQL to CheckoutRepository. BookingRepository 773 to 685 lines. Weighted branches 256 unchanged, CC 353 to 356 including extracted replay validation. Compared SQL literals and annotations. Service transactions, advisory locking and idempotent attachment stay intact. CheckoutApiTest covers cross-owner and cross-tenant denial. Local Gradle download refused, require Home Services CI.

## R2 — Partner profile

Moved company profile reads and writes to PartnerProfileController, PartnerProfileService and PartnerProfileRepository. Retained the owner permission check, transactional write and tenant predicate. Added denied writes for viewer, staff and manager. BookingControllers 334 → 322 lines, BookingService 578 → 562 and BookingRepository 541 → 507. Estimated cyclomatic sum 304 → 308, nesting-weighted score unchanged at 187. Integration checks pending CI.

## R2 — Partner statistics

Separated partner reporting HTTP, access checks and SQL. BookingRepository 685 to 596 lines, BookingService 648 to 619 and BookingControllers 364 to 345. CC 346 to 349, weighted 222 unchanged. Verified SQL, route and annotation parity including repeatable-read and BOOKINGS_READ_ALL. Retained PartnerContractsApiTest and PartnerMembersApiTest denial coverage. JVM verification in CI.

## R2 — Booking availability

BookingSlotService owns slot enumeration and the shared creation and rescheduling checks. Rescheduling still excludes the current booking. No change to authorization, transaction entry points or SQL. BookingService 578 → 520 lines, estimated cyclomatic sum 151 → 150, weighted score 155 → 149. Booking, lifecycle and team schedule coverage runs in CI.

## R2 — Specialists and schedules

SpecialistController and SpecialistService own team changes, invitations, profile and weekly schedules. SpecialistRepository and BookingScheduleRepository share the transaction-bound JdbcClient. BookingRepository 1250 → 979 lines, BookingService 823 → 659 and BookingControllers 431 → 364. Compared parsed method names, SQL and other literals and annotations against a51428c. Only the new Spring components and controller base path added tokens. Gradle download blocked locally. JVM and database checks require CI.

## R2 estimates and evidence

After #679 merged at ad00ab0, separated work-photo and estimate controllers,
services and persistence. BookingService 994 → 823 lines, BookingRepository
1377 → 1250 and BookingControllers 525 → 431. Shared lockBooking remains in
BookingRepository for the completion, review, estimate and upload flows.
Retained all previous method names, annotations and strings in the affected
Java syntax trees. Run EstimateApiTest and PhotoApiTest in full Home Services CI.

## R8 — Pro actions and completion

JobScreen 4346 → 954 lines. Isolated customer, action, decline, completion and report routes, status, progress, photos and detail cards. Analyzer clean, 59 passed, 26 skipped. Two opt-in capture runs passed all 24 scenarios. Next review the remaining state and action handlers. Track missed history tap separately.

## R8 first slice

Job screen 4988 → 4346 lines. Extracted two routes and the shared fact row.
Moving status labels to a presentation helper removed all four detected Pro
cyclic edges (repository 59 → 55). Local analyzer passed with fatal infos.
59 tests passed, 26 skipped. Two capture comparisons in design/verification/pro/MATRIX.md.

## R9 Control estimate tab

Extracted the estimate tab and shared display functions. Orders screen shrank from 1958 to 1559 lines. Removed both Control cycle edges. Analyzer clean, 102 tests passed, 66 skipped. Order detail still needs decomposition.

## R3 first slice

Prepared independently against 4752c56. PaymentsService 729 → 466 lines.
SettlementLedger handles captures, reversals and provider receipts. SettlementQueries
owns finance projections and FINANCE_READ. IntentRow shares the exact projection
and mapper between locked commands and reads. Commission tests use the moved
calculation unchanged. Local syntax and literal comparison passed. PR #681 passed CI and merged as 64be1eb.
Marketing push arrived separately in #672. Reassess before changing marketing.

## R7–R10 localization slice

Replaced the inline primary dictionaries with compile-time spreads by feature.
Compared Dart-evaluated original and formatted maps key by key for ru, kk and en.
All 5397 values match. Locale selection, fallback order, supplemental dictionaries
and formatting functions remain in their original libraries.

| App | strings.dart lines before → after | Entries per locale | Flutter tests passed | Skipped |
|---|---|---:|---:|---:|
|Business|1952 → 161|609|134|64|
|Pro|1913 → 258|547|59|26|
|Control|2035 → 129|643|102|66|

Local Flutter 3.50.1 fatal-infos analysis passed for all three applications.
No golden updates. These suites do not establish emulator or DEV E2E coverage.

Separate functional backlog item: Business profile requests companyStatusActive.
English defines companyStatusVerified instead. Preserve existing lookup here.

## R11 — Client capture navigation

Reproduced two broken opt-in Client screenshot flows on d8141f4. Reused openPhoneSignIn from the guest profile and the checkout-back address key. Added a support destination assertion. Both themes now pass (16 PNGs). Analyzer clean. Test file 100 → 103 lines. On b1daca2 the P9 test now explicitly discards the unsent rating. Verified both review and estimate screenshots locally. No production or golden baseline changes.

## R11 — Business workflow tests

Split the 830-line Business scenario suite into workspace (192), order history (236), disputes (173) and team operations (324). All 24 test titles preserved and all 24 passed in isolation. Full Business suite 147 passed, 65 skipped. Analyzer clean. No design-capture or production files changed.

## R11 — Business design captures

The 914-line capture suite now has a 13-line entry point, five scenario modules and shared fixtures. Largest module 493 lines. Kept all 50 test declarations and both parameterized loops. The original capture command still works. Five captures matched byte for byte on b1daca2 including updated order detail and notification fixtures from #748. Analyzer clean. The workflow now watches extracted modules and runs the previously omitted orders suite in a separate output directory. All three order captures rendered locally. No production changes.

## R11 — Business UI fixtures

Replaced the 938-line ui_test.dart with workspace, order details and queue suites (191, 150 and 262 lines). Shared order and service fixtures no longer require imports from test entry points. All 34 distinct test titles in the two source suites preserved. Business analyzer clean, 136 passed and 64 skipped.

## R11 — Checkout capture steps

Shared slot selection and address entry with the functional checkout suite. Both optional checkout journeys now verify placement and tracking at 320 and 360 dp. Preserved 14 capture names. checkout_test.dart 456 → 433 lines, screenshots_test.dart 80 → 93, shared steps 29. Local analyzer clean and 24 checkout, screenshot and golden tests passed. No production changes.

## R11 — Pro empty history

Repaired the off-screen hit in fixture 83. Assert tab hit-testing and localized empty titles. Two runs of 16 captures matched, only 83 changed from baseline. Analyzer clean, 59 passed, 26 skipped in the regular suite.

## R11 Pro test organization

After #686, moved the shared jobs fake out of ui_test.dart (928 → 543 lines).
The 1342-line capture suite now registers four scenario groups through the same
entry point. The 24 test names are unchanged. Local Flutter 3.50.1 analysis
passed with fatal infos. The regular suite passed 59 tests and skipped 26.
All 24 design capture scenarios passed separately with the required fonts and
output directory, producing 119 PNGs. Other opt-in comparisons remain separate.
