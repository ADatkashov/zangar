# ZANGAR Client - screen master plan

Owner brief 2026-12-21, amended the same day: strictly one screen at a time (reference -> Flutter -> backend -> database -> integration -> tests -> DEV verification -> docs -> short report), then **move to the next screen automatically without waiting for owner confirmation** (PR granularity: see Delivery process); continue until Client is complete. An external blocker is recorded in `BLOCKERS.md` and work continues on independent screens. An unfinished screen is never marked ready. ACCEPTED / PRODUCTION_READY remain owner/release decisions and are not set by the agent.

Sources reconciled (not replaced): `design/home-services/client/README.md` (51 owner JPEGs, `WhatsApp Image 2026-12-12 at <suffix>`), `docs/client/CLIENT_IMPLEMENTATION_MATRIX.md` (functional matrix), `design/verification/client/MATRIX.md` (visual matrix), `NEXT_TASK.md`. This folder is the screen-by-screen *execution* view; those documents keep their roles and are updated whenever a screen here changes status.

51 reference files = 46 screens: 23 is a rejected variant of 07, 29 a rejected variant of 30, 36/37 theme variants (one implementation), 50 is a landscape collage (not a screen), 51 is the wireframe of 01.

## Delivery process (amended 2026-12-21, supersedes one-PR-per-screen)

Work stays strictly one screen at a time and continuous (no waiting for the owner), but PRs are per functional section of 5-10 screens, not per screen. After each screen: local checks (analyze, affected tests), a separate commit, matrix update. Full CI, CodeRabbit and merge happen once per section: sync with main first, open the PR, fix CodeRabbit findings, merge on green required CI per AGENTS.md, then verify on DEV. No APK per screen: local renders for visual checks, a DEV APK only under the release gates (once per merged section at most). Security, shared API and database changes that are critical go to separate small PRs. Required CI is never weakened or skipped. PRs must not grow too large: split a section if it passes ~10 screens or touches shared contracts.

| Batch | Screens | Section | State |
|---|---|---|---|
| A | 1-5 | Entry and sign-in | screen 1 merged (PR #739, d9ddbc9); 2-4 in progress; 5 blocked (legal) |
| B | 6-11 | City, home, catalog, search, details, favourites | planned |
| C | 12-16 | Checkout and order placed | planned |
| D | 17-26 | Orders lifecycle, payment, review, disputes | planned |
| E | 27-43 | Notifications, profile, addresses, settings, security, support, logout | planned |
| F | 44-46 | Delete account (blocked), offline, empty/skeleton states | planned |

## Ordering rationale

Guest Mode is a hard requirement (API 1.36.0): a signed-out launch lands on Home and sign-in is requested only by protected actions (`AuthGuard`), after which the user resumes the original action. The order follows the first-run journey (entry -> sign-in -> discovery -> checkout -> order lifecycle -> account), and dependencies come before dependants (a screen is never accepted before the screen it opens from).

Status vocabulary (owner): NOT_STARTED, AUDITED, IN_PROGRESS, UI_IMPLEMENTED, BACKEND_INTEGRATED, VISUAL_VERIFIED, TESTED, DEV_VERIFIED, READY_FOR_OWNER_REVIEW, ACCEPTED, PRODUCTION_READY, BLOCKED. Carried-over statuses from older matrices are shown separately and have **not** been re-verified in this programme: only the status column counts.

Per-screen fields not repeated in every row: Flutter navigation is widget-based (`Navigator.push` / shell tabs) from the entry point listed; tables and migrations are owned by `services/home-services` (Flyway) and listed only where a screen introduces them (none of the screens before #5 need a migration); readiness criteria = `SCREEN_ACCEPTANCE_CRITERIA.md`; PR / test / screenshot links live in `SCREEN_STATUS_MATRIX.md` and `COMPLETED_SCREENS.md`.

| # | Reference (`...at <suffix>`) | Screen | Purpose | Flutter | Entry point | API | Depends on | Status | Carried-over claim (not re-verified) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | `11.09.51 (2).jpeg` | Splash | Brand screen while the stored session is restored | `lib/shell/splash_screen.dart` | App launch, `SignInPhase.restoring` (`lib/app.dart`) | none (no backend) | - | VISUAL_VERIFIED | DESIGN_IN_PROGRESS |
| 2 | `11.09.51 (3).jpeg` | Welcome onboarding | 3-slide intro, once per install, guest-friendly (Continue / Sign in / Register) | `lib/shell/welcome_screen.dart` | First launch without session, `AppSettings.welcomeSeen` | none (local flag) | 1 | AUDITED | DESIGN_IN_PROGRESS |
| 3 | `11.09.51 (4).jpeg` | Phone sign-in | Phone entry (+7 default, KZ/RU/KG/UZ), starts Keycloak OTP | `lib/ui/sign_in_screen.dart (`_phoneForm`)` | Welcome, AuthGuard, guest profile | Keycloak phone OTP via `zangar_identity` (ADR-009) | 2 | AUDITED | DESIGN_VERIFIED (DEV guest capture) |
| 4 | `11.09.51 (5).jpeg` | SMS code entry | 6-digit OTP (server challenge length), resend timer, change phone | `lib/ui/sign_in_screen.dart (`_SmsCodeField`)` | Phone sign-in | Keycloak OTP verify/resend | 3 | AUDITED | DESIGN_IN_PROGRESS |
| 5 | `11.09.51 (6).jpeg` | Registration | Name, surname, city, agreement | `none` | Post-OTP first sign-in | `PUT /me/profile` | 4, 6 | BLOCKED | BLOCKED (legal texts) |
| 6 | `11.09.51 (8).jpeg` | City picker (photo grid, owner-selected) | Choose the city; reloads Home | `lib/shell/city_picker_screen.dart` | Home / shell header | `GET /me/geo/cities`, `PUT /me/profile/city` | 7 | AUDITED | DESIGN_IN_PROGRESS |
| 7 | `11.09.49.jpeg` | Home | Guest landing: city, search, banner, categories, popular services | `lib/shell/super_home.dart, lib/home/*` | Shell tab 1 | `GET /me/home`, favourites | 1, 6 | AUDITED | DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 8 | `11.09.49 (1).jpeg` | Catalog with category chips | Browse services by category | `lib/shell/catalog_tab.dart, lib/catalog/*` | Shell tab 2 | `GET /me/catalog/services` | 7 | AUDITED | DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 9 | `11.09.51 (9).jpeg` | Search results | Services / Masters / Companies with sort | `lib/search/search_screen.dart` | Catalog search submit | `GET /me/catalog/services|masters|companies` | 8 | AUDITED | DESIGN_IN_PROGRESS |
| 10 | `11.09.49 (2).jpeg` | Service details | Gallery, includes, master card, order button | `lib/service_details/*` | Catalog / Home / Search / Favourites | `GET /me/catalog/services/{id}` | 8 | AUDITED | DESIGN_VERIFIED / VERIFIED_ON_DEV |
| 11 | `11.09.51.jpeg` | Favorites | Saved services (guest: asks to sign in, then resumes) | `lib/favorites/favorites_screen.dart` | Catalog header heart, profile | `GET /me/favorites`, `PUT|DELETE /me/favorites/{id}` | 10, 3 | AUDITED | DESIGN_IN_PROGRESS |
| 12 | `11.09.49 (3).jpeg` | Checkout - details | Date/time slot, description, photos | `lib/checkout/details_screen.dart` | Service details (AuthGuard) | Slots, order photos, price snapshot | 10, 3-4 | AUDITED | DESIGN_IN_PROGRESS |
| 13 | `11.09.49 (4).jpeg` | Checkout - address | Map point, entrance/floor/apartment | `lib/checkout/address_screen.dart, address_map.dart` | Checkout details | Geo reverse/search, saved addresses | 12 | AUDITED | DESIGN_IN_PROGRESS |
| 14 | `11.09.52.jpeg` | Add address | Map-first add form | `lib/shell/addresses_screen.dart (add form)` | Addresses, checkout | Addresses CRUD, geo | 13 | AUDITED | DESIGN_IN_PROGRESS |
| 15 | `11.09.51 (10).jpeg` | Order confirmation | Summary and idempotent order creation | `lib/checkout/confirm_screen.dart` | Checkout address | Draft, idempotent create | 13 | AUDITED | DESIGN_IN_PROGRESS |
| 16 | `11.09.49 (5).jpeg` | Order placed | Result and next steps | `lib/checkout/order_placed_screen.dart` | Confirmation | Order number sequence | 15 | AUDITED | DESIGN_IN_PROGRESS |
| 17 | `11.09.49 (6).jpeg` | My orders (+ empty state 48; rejected variant 23) | Tabs, cards, progress | `lib/orders/orders_screen.dart` | Shell tab 3 (AuthGuard) | `GET /me/orders` | 16 | AUDITED | DESIGN_IN_PROGRESS |
| 18 | `11.09.49 (10).jpeg` | Order history | Timeline, photos, documents, actions | `lib/orders/order_history_screen.dart` | Orders list | Order detail/events/actions | 17 | AUDITED | DESIGN_IN_PROGRESS |
| 19 | `11.09.49 (11).jpeg` | Estimate approval | Approve / reject estimate lines | `lib/orders/estimate_screen.dart` | Order history | Estimate API | 18 | AUDITED | DESIGN_IN_PROGRESS |
| 20 | `11.09.50.jpeg` | Reschedule | New slot for an order | `lib/orders/order_sheets.dart (RescheduleOrderScreen)` | Order history | `POST /booking-requests/{id}/reschedule` | 18 | AUDITED | DESIGN_IN_PROGRESS |
| 21 | `11.09.50 (1).jpeg` | Cancel order | Reason and confirmation | `lib/orders/order_sheets.dart (CancelOrderScreen)` | Order history | Cancel with reason | 18 | AUDITED | DESIGN_IN_PROGRESS |
| 22 | `11.09.49 (12).jpeg` | Work result | Photo report, confirm completion | `lib/orders/work_result_screen.dart` | Order history | `confirmCompletion` | 18 | AUDITED | DESIGN_IN_PROGRESS |
| 23 | `11.09.49 (8).jpeg` | Payment for order | Pay (DEV mock provider only) | `lib/payments/payment_screen.dart` | Order history | Payment intents API | 18 | AUDITED | DESIGN_IN_PROGRESS / MOCK |
| 24 | `11.09.49 (9).jpeg` | Review the master | Stars, criteria, text, photos | `lib/orders/review_screen.dart` | Completed order | Review create | 22 | AUDITED | DESIGN_IN_PROGRESS |
| 25 | `11.09.50 (2).jpeg` | Open dispute | Reason, description | `lib/ui/feedback_section.dart (DisputeScreen)` | Order history | Dispute create | 18 | AUDITED | DESIGN_IN_PROGRESS |
| 26 | `11.09.50 (3).jpeg` | Dispute details | Message thread with Control | `lib/disputes/thread_screens.dart` | Order history / notifications | Thread API (V22) | 25 | AUDITED | DESIGN_IN_PROGRESS |
| 27 | `11.09.50 (4).jpeg` | Notifications center | Feed, read/clear | `lib/shell/notifications_screen.dart` | Header bell (AuthGuard) | Notification feed | 3 | AUDITED | DESIGN_IN_PROGRESS |
| 28 | `profile-2026-12-24.png` | Profile | Hub: person, addresses, settings, support | `lib/shell/profile_tab.dart, guest_profile.dart` | Shell tab 4 | Profile load/save | 3 | AUDITED | DESIGN_IN_PROGRESS |
| 29 | `11.09.50 (6).jpeg` | Edit profile | Name, surname, city | `lib/shell/edit_profile_screen.dart` | Profile | `PUT /me/profile` | 28 | AUDITED | DESIGN_IN_PROGRESS |
| 30 | `11.09.50 (5).jpeg` | My addresses | Saved addresses | `lib/shell/addresses_screen.dart` | Profile | Addresses CRUD | 28 | AUDITED | DESIGN_IN_PROGRESS |
| 31 | `11.09.50 (7).jpeg` | Payment methods | Saved methods (mock API) | `lib/payments/payment_methods_screen.dart` | Profile | Mock saved-methods API | 28 | AUDITED | DESIGN_IN_PROGRESS / MOCK |
| 32 | `settings-2026-12-24.png` | Settings hub | Language, theme, security, support entry | `lib/shell/settings_screen.dart` | Profile | Local settings | 28 | AUDITED | DESIGN_IN_PROGRESS |
| 33 | `11.09.52 (2).jpeg` | Language selection | RU / KK / EN | `lib/shell/settings_screen.dart` | Settings | Local settings | 32 | AUDITED | DESIGN_IN_PROGRESS |
| 34 | `11.09.52 (4).jpeg` | Theme selection (list variant; 36 = alternative) | Light / dark / system | `lib/shell/settings_screen.dart` | Settings | Local settings | 32 | AUDITED | DESIGN_IN_PROGRESS |
| 35 | `11.09.52 (5).jpeg` | Security hub | Sign-in methods, devices | `lib/security/security_screen.dart` | Settings | `GET /me/security/credentials` | 32, 3 | AUDITED | DESIGN_IN_PROGRESS |
| 36 | `11.09.52 (6).jpeg` | Passkey list | List / remove passkeys | `lib/security/security_screen.dart` | Security hub | `GET|DELETE /me/security/credentials` | 35 | AUDITED | DESIGN_IN_PROGRESS |
| 37 | `11.09.52 (7).jpeg` | Active devices | Sessions list, terminate | `lib/security/security_screen.dart` | Security hub | `GET|DELETE /me/security/sessions` | 35 | AUDITED | DESIGN_IN_PROGRESS |
| 38 | `11.09.52 (8).jpeg` | Support hub | Create / list appeals, FAQ | `lib/shell/support_screen.dart` | Settings / profile | Support requests | 28 | AUDITED | DESIGN_IN_PROGRESS |
| 39 | `11.09.52 (9).jpeg` | Create appeal | Topic, text, photos | `lib/shell/support_screen.dart` | Support hub | Support create (V29 attachments) | 38 | AUDITED | DESIGN_IN_PROGRESS |
| 40 | `11.09.52 (10).jpeg` | My appeals | Filter and list | `lib/shell/support_screen.dart` | Support hub | Support list | 38 | AUDITED | DESIGN_IN_PROGRESS |
| 41 | `11.09.52 (11).jpeg` | Appeal details | Correspondence thread | `lib/disputes/thread_screens.dart (SupportThreadScreen)` | My appeals | Thread API (V22) | 40 | AUDITED | DESIGN_IN_PROGRESS |
| 42 | `11.09.52 (12).jpeg` | Logout confirmation | Confirm sign-out, clear local caches | `lib/shell/profile_tab.dart (dialog)` | Profile | `zangar_identity` logout | 28 | AUDITED | DESIGN_IN_PROGRESS |
| 43 | `11.09.52 (13).jpeg` | Logged-out screen | Sign in again / continue as guest | `lib/shell/logged_out_screen.dart` | After real sign-out | none | 42 | AUDITED | DESIGN_IN_PROGRESS |
| 44 | `11.09.52 (14).jpeg` | Delete account | Account deletion | `none` | Settings / security | none yet (no endpoint) | 35 | BLOCKED | BLOCKED (legal/retention) |
| 45 | `11.09.52 (16).jpeg` | Offline state | Full-screen no-network state | `lib/ui/async_view.dart, per-screen states` | Any network screen | n/a | all | AUDITED | DESIGN_IN_PROGRESS |
| 46 | `11.09.52 (15).jpeg` | Empty / skeleton states (48, 51 refs) | Cross-cutting empty and loading presentation | `per-screen` | - | n/a | all | AUDITED | IMPLEMENTED |

Full reference path: `design/home-services/client/WhatsApp Image 2026-12-12 at <suffix>`. Screen 1 (Splash) is the current screen; see `CURRENT_SCREEN.md`.


> **Navigation programme (2026-12-21):** central back-handling fixed in `HomeShell`/`SignInScreen`/`app.dart`; navigation is a completion criterion of every screen. See `NAVIGATION_MAP.md`.
