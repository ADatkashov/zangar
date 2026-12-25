# ZANGAR Client — implementation status per reference

Last updated: 2026-12-12. Canonical implementation matrix (single writer):
`docs/client/CLIENT_IMPLEMENTATION_MATRIX.md`. This file is the per-reference view of that matrix
plus the emulator/owner evidence recorded in `NEXT_TASK.md`; when they disagree, the matrix and
`NEXT_TASK.md` win.

Paths note: the working brief named `design/client` with an expected 93 layouts. The repository's
actual owner-supplied set (2026-12-12, replacing the previous set) is the **51 JPEGs in this folder**
(`design/home-services/client/`), mapped in `README.md`. There is no `design/client` folder; this
status file therefore lives next to the actual references. Duplicates/variants in the set: orders
variants (07 vs 23), city-picker variants (29 vs 30), theme variants (36 vs 37); 50 is a collage,
not a screen. Owner device acceptance for orders screens 8-10 and the pay flow is still pending
(emulator evidence exists).

Statuses: `TODO` · `IN_PROGRESS` · `IMPLEMENTED` · `TESTED` · `VERIFIED_ON_DEV` · `BLOCKED`.

| # | Reference (file suffix) | Screen | Flutter implementation | API | Status | Evidence / limitations |
|---|---|---|---|---|---|---|
| 01 | `11.09.49.jpeg` | Home | `shell/super_home.dart`, `home/*` | `GET /me/home`, favorites, cities | VERIFIED_ON_DEV | Owner device + emulator light/dark captures; DEV photos are low-res crops (real photography needed before PROD) |
| 02 | `11.09.49 (1).jpeg` | Catalog with category chips | `shell/catalog_tab.dart`, `catalog/*` | `GET /me/catalog/services` | VERIFIED_ON_DEV | Emulator catalog/search captures + goldens |
| 03 | `11.09.49 (2).jpeg` | Service details | `service_details/*` | `GET /me/catalog/services/{id}` | VERIFIED_ON_DEV | Owner device screenshots; emulator `verify_details`; no master profile screen (chevron hidden), share is text-only |
| 04 | `11.09.49 (3).jpeg` | Checkout — details | `checkout/details_screen.dart` | Slots, order photos, server price snapshot | VERIFIED_ON_DEV | Emulator `verify_checkout` reached the placed screen with real order numbers; restart persistence not device-verified |
| 05 | `11.09.49 (4).jpeg` | Checkout — address (map) | `checkout/address_screen.dart`, `address_map.dart` | Geo reverse/search, city boxes, saved addresses | VERIFIED_ON_DEV | Emulator captures light/dark/KK/EN; Android location-permission prompt not yet exercised on a device; map tiles now via KUNDE Maps SDK (MapLibre/PMTiles), geo search/reverse behind the server seam (Nominatim default, KUNDE when configured) - production hosting pending |
| 06 | `11.09.49 (5).jpeg` | Order placed | `checkout/order_placed_screen.dart` | Idempotent create, `Z-100001…` numbers | VERIFIED_ON_DEV | Emulator created real orders; opening the order from this screen after an emulator loss was not verified |
| 07 | `11.09.49 (6).jpeg` | My orders (progress stepper) | `orders/orders_screen.dart` | `GET /me/orders` (tabs/q/cursor/counts) | VERIFIED_ON_DEV | Emulator captures 48835817654 light/dark; owner device acceptance pending |
| 08 | `profile-2026-12-24.png` | Profile | `shell/profile_tab.dart` | Profile, phone, avatar, reviews | IMPLEMENTED | Headless compare in `design/verification/client/profile-settings-2026-12-24/`. Wallet, ZANGAR Plus and promo codes hidden (no working feature). Not yet DEV-verified. |
| 09 | `11.09.49 (8).jpeg` | Payment for order | `payments/payment_screen.dart` (direct / online by `mode`) | `GET /me/payment-config`, payment-options, payment-intents, claim/cancel (docs/payments/DIRECT_PAYMENT.md) | TESTED | Direct mode: widget + wire tests, headless compare in `design/verification/client/direct-payment-2026-12-25/`. The direct flow is **not yet DEV-verified**; emulator run 48988446588 covered only the former mock screen, which remains for `mode=online` |
| 10 | `11.09.49 (9).jpeg` | Review the master | `orders/review_screen.dart` | Review create, criteria, ≤5 photos | VERIFIED_ON_DEV | Emulator pre/post-rate captures; sent/published states not separately captured; KK/EN unreviewed |
| 11 | `11.09.49 (10).jpeg` | Order history | `orders/order_history_screen.dart` | Order detail/events/actions/documents | VERIFIED_ON_DEV | Emulator history + scrolled captures; completion act always `not_issued` server-side |
| 12 | `11.09.49 (11).jpeg` | Estimate approval | `orders/estimate_screen.dart` | Estimate propose/approve/reject/withdraw | TESTED | Orders widget tests + emulator fixtures; no estimate comment thread ("discuss" routes to dispute/support) |
| 13 | `11.09.49 (12).jpeg` | Work result | Completion block in order history + `orders/order_photos.dart` viewer | `confirmCompletion`, work photos | TESTED | Widget tests; full-screen photo viewer exists for work photos |
| 14 | `11.09.50.jpeg` | Reschedule date/time | Reschedule sheet in `orders/order_sheets.dart` | `POST /booking-requests/{id}/reschedule` | TESTED | Reference is a separate screen with a reason field the API does not have; sheet flow is the implemented equivalent |
| 15 | `11.09.50 (1).jpeg` | Cancel order | Cancel sheet, `orders/order_sheets.dart` | Cancel with optional reason | VERIFIED_ON_DEV | Emulator captured a cancelled order with reason; reference reason taxonomy vs free text differs |
| 16 | `11.09.50 (2).jpeg` | Open dispute | `ui/feedback_section.dart` (`DisputeScreen`) | Dispute create; one open per order | TESTED | Orders widget tests; photos/video on open are not in the contract (thread photos attach to messages) |
| 17 | `11.09.50 (3).jpeg` | Dispute details (message thread) | `disputes/thread_screens.dart` (`DisputeThreadScreen`) | Thread API 1.27.0 (V22): messages, thread photos, cancel | TESTED | `threads_test.dart` (controller/wire/widgets); master messages + 4-step stepper from the reference are deliberately not faked (contract: consumer↔Control only); emulator capture pending the lane-A script |
| 18 | `11.09.50 (4).jpeg` | Notifications center | `shell/notifications_screen.dart` | Notification feed, read/clear | TESTED | Widget tests (count/list/clear/empty/error); push (FCM) not started (NTF-02 TODO) |
| 19 | `11.09.50 (5).jpeg` | My addresses | `shell/addresses_screen.dart` | Addresses CRUD with point/labels | TESTED | `address_sync_test`; presentation polish pending visual sweep |
| 20 | `11.09.50 (6).jpeg` | Edit profile | Name sheet in profile tab (name + surname since API 1.39.0/V27, auto-opens once after first sign-in when no name is stored) | `PUT /me/profile` (name, surname) | IN_PROGRESS | Verified-phone display (phone claim deliberately absent from default tokens — PII; needs a scope/Admin-REST decision) and avatar upload (no media storage) not built; city editing exists |
| 21 | `11.09.50 (7).jpeg` | Payment methods | `payments/payment_methods_screen.dart` | Saved-methods API, `mode=online` only | TESTED | Hidden in direct mode (profile row opens payment history, see `design/verification/client/direct-payment-2026-12-25/`); real wallets need PSP tokenization contracts |
| 22 | `11.09.51.jpeg` | Favorites | `favorites/favorites_screen.dart` (service cards, optimistic heart removal with rollback, empty/error/retry) from the catalog header heart and the profile menu; toggles in Home/catalog/details via `home_controller` | `GET /me/favorites` (API 1.29.0), `PUT|DELETE /me/favorites/{id}` | TESTED | Backend `HomeApiTest` + client `favorites_test.dart`; toggle persistence after restart emulator-verified earlier; Masters/Discounts tabs from the reference are not built (no such data in the contract — not faked); emulator capture of the new screen pending the lane-A script |
| 23 | `11.09.51 (1).jpeg` | My orders (variant: All tab, HS-####) | — (variant rejected) | Server `Z-` numbers | IMPLEMENTED | Owner decision recorded: keep the implemented tabs/cards and server numbers, not this variant |
| 24 | `11.09.51 (2).jpeg` | Splash (dark, sparkle logo) | `shell/splash_screen.dart` | n/a | IMPLEMENTED | Sparkle mark on splash/sign-in; 3-slide carousel not implemented; brand unification pending |
| 25 | `11.09.51 (3).jpeg` | Welcome onboarding | `shell/welcome_screen.dart` 3-slide carousel (sparkle, dots, Continue/Sign-in/Register, language chip), once per install | n/a | TESTED | `welcome_test.dart`; illustration is icon composition (no reference artwork copied); emulator capture pending lane A |
| 26 | `11.09.51 (4).jpeg` | Phone sign-in | `ui/sign_in_screen.dart` via `zangar_identity` (ADR-009) | Keycloak phone OTP, PKCE S256 | VERIFIED_ON_DEV | Emulator sign-in captures; no passkey button in the native form (SDK has no passkey API) |
| 27 | `11.09.51 (5).jpeg` | SMS code entry | `_SmsCodeField` | OTP verify/expiry/resend (server) | VERIFIED_ON_DEV | **6 digits** from the server challenge (reference 4 boxes is a mock — never implemented, see AGENTS.md); paste/autofill/resend covered by tests |
| 28 | `11.09.51 (6).jpeg` | Registration | Partial (name sheet post-login) | `PUT /me/profile` | TODO | Deferred by the same decision as 25; agreement links need owner legal texts |
| 29 | `11.09.51 (7).jpeg` | City picker — list variant | — (variant rejected) | `GET /me/geo/cities` | TODO | Owner-selected variant is 30 (photo grid); this variant is not built |
| 30 | `11.09.51 (8).jpeg` | City picker — photo-grid variant | `shell/city_picker_screen.dart` | `GET /me/geo/cities`, `PUT /me/profile/city` | VERIFIED_ON_DEV | Emulator run 48953130670 (light, switched to Astana, dark, Almaty restored); tiles are gradients/icons until licensed photos are supplied |
| 31 | `11.09.51 (9).jpeg` | Search results (Services/Masters/Companies) | `search/search_screen.dart` (debounced query, three tabs with server totals, services sort sheet, city chip, paging, empty/error states) from the catalog search field submit | `GET /me/catalog/services?sort=`, `/me/catalog/masters`, `/me/catalog/companies` (API 1.30.0) | TESTED | `search_test.dart` (controller/wire/widgets); master/company cards are informational (no profile screens in the contract); price/rating filter chips not built (no API params); emulator capture pending the lane-A script |
| 32 | `11.09.51 (10).jpeg` | Order confirmation | `checkout/confirm_screen.dart` | Draft, idempotent create, server snapshot | TESTED | Goldens light/dark + emulator capture; server price truth kept over the reference variant |
| 33 | `11.09.52.jpeg` | Add address | Checkout address flow | Geo + address create | TESTED | Standalone add-from-list presentation is partial vs the reference sheet |
| 34 | `settings-2026-12-24.png` | Settings hub | `shell/settings_screen.dart` | Local settings, account deletion | IMPLEMENTED | Headless compare in `design/verification/client/profile-settings-2026-12-24/`. Not yet DEV-verified. |
| 35 | `11.09.52 (2).jpeg` | Language selection | Segmented control + sign-in switcher | Local settings (keystore) | IMPLEMENTED | Immediate switch; dedicated flag screen is presentation-only |
| 36 | `11.09.52 (3).jpeg` | Theme selection — multi-service preview | — (preview tiles out of scope) | Local settings | IMPLEMENTED | Theme switching works (light/dark/system); Taxi/Food preview tiles are future verticals |
| 37 | `11.09.52 (4).jpeg` | Theme selection — list variant | Settings segmented control | Local settings | IMPLEMENTED | Same implementation as 36 |
| 38 | `11.09.52 (5).jpeg` | Security hub | `security/security_screen.dart` from the profile menu (sign-in methods, devices) | `GET /me/security/credentials` (API 1.33.0 seam, live since lane-D provisioning: `zangar-api-admin` service client + deploy-time KC env sync) | VERIFIED_ON_DEV | Emulator capture (run 49144887997) shows the real hub against DEV Keycloak; `security_test.dart` + backend `AccountSecurityApiTest`; phone change stays in the browser required-action flow |
| 39 | `11.09.52 (6).jpeg` | Passkey list | Passkey rows with remove (confirm) in the hub; empty state honest (live-verified empty on DEV) | `GET|DELETE /me/security/credentials` (password credential protected server-side) | TESTED | Add-passkey is Phase 2 (browser fallback; no SDK WebAuthn; account console is locked down by realm design) |
| 40 | `11.09.52 (7).jpeg` | Active devices | Session rows (current badge, clients, IP as returned, started/last-access), terminate one/others with confirmation | `GET|DELETE /me/security/sessions` | VERIFIED_ON_DEV | Emulator capture (run 49144887997) lists real Keycloak sessions of the fixture user with terminate actions; no geo derived from IP (mock locations never shown) |
| 41 | `11.09.52 (8).jpeg` | Support hub | `shell/support_screen.dart` (FAQ + write + list) | Support requests | IMPLEMENTED | Phone/WhatsApp/email quick-help targets are owner-supplied config, not wired |
| 42 | `11.09.52 (9).jpeg` | Create appeal (attachments) | Support form with photo drafts (reserve/upload against the client-generated request id, API 1.41.0 + V29) | Support create | TESTED | Creation attaches atomically to the opening message (422 rolls back); thread screen suppresses the synthesized opening when the server row exists; PDF/video unsupported (images only, as everywhere) |
| 43 | `11.09.52 (10).jpeg` | My appeals | Support list in the hub | Support list | TESTED | `support_test`; counts/presentation may differ from the reference (visual sweep) |
| 44 | `11.09.52 (11).jpeg` | Appeal details (correspondence thread) | `disputes/thread_screens.dart` (`SupportThreadScreen`) | Thread API 1.27.0 (V22) | TESTED | `threads_test.dart` widget (opening + answer + reply); emulator capture pending the lane-A script |
| 45 | `11.09.52 (12).jpeg` | Logout confirmation | Confirmation dialog in profile (cancel keeps the session; confirm clears local caches and signs out) | `zangar_identity` logout | TESTED | `ui_test` full path covers cancel (no logout call) and confirm; `shell_test` covers the address-book clear |
| 46 | `11.09.52 (13).jpeg` | Logged-out screen | `LoggedOutScreen` in `shell/welcome_screen.dart`, shown after a real sign-out with a sign-in-again action | n/a | TESTED | `welcome_test.dart`; emulator capture pending lane A |
| 47 | `11.09.52 (14).jpeg` | Delete account | — | No deletion endpoint | BLOCKED | Owner/legal decision required (order history, reviews, disputes, Identity user retention) — lane D |
| 48 | `11.09.52 (15).jpeg` | Empty orders state | Orders empty states | Orders list | IMPLEMENTED | Widget tests; "All" tab variant differs (see 23) |
| 49 | `11.09.52 (16).jpeg` | Offline state | `ZOfflineState` + per-screen honest error/stale states | n/a | IN_PROGRESS | Dedicated full-screen offline presentation not built (minor) |
| 50 | `11.09.52 (17).jpeg` | Support MVP summary sheet (collage) | — | — | N/A | Landscape collage of support screens, not a screen itself |
| 51 | `11.09.52 (18).jpeg` | Home wireframe/skeleton variant | Home skeleton/error/stale states | `GET /me/home` | IMPLEMENTED | Skeleton states exist per screen; fidelity to this wireframe is part of the visual sweep |

## Summary counts (51 references)

- VERIFIED_ON_DEV: 16 (01, 02, 03, 04, 05, 06, 07, 09, 10, 11, 15, 26, 27, 30, 38, 40)
- TESTED: 19 (12, 13, 14, 16, 17, 18, 19, 21, 22, 25, 31, 32, 33, 39, 42, 43, 44, 45, 46)
- IMPLEMENTED: 10 (08, 23, 24, 34, 35, 36, 37, 41, 48, 51 — 23/36/37 are variants sharing one implementation each)
- IN_PROGRESS: 2 (20, 49)
- TODO: 2 (28 deferred pre-auth flow — post-login profile completion exists instead, 29 rejected variant)
- BLOCKED: 1 (47 — owner/legal retention decision)
- N/A: 1 (50 collage)

## Mock inventory (DEV/TEST only, never PROD)

- Identity SMS: fake provider on DEV; real SMS provider + legal approvals are owner-gated before PROD.
- Payments: production behaviour is direct payment to the business (commission 0%, business confirms). Server `MockPaymentProvider` stays DEV/TEST only for `mode=online`; a real PSP replaces it behind the same API.
- Maps/geocoding: client map on the KUNDE Maps SDK (MapLibre/PMTiles); search/reverse via the server geo seam (Nominatim default, KUNDE platform when configured; rate-limited, cached); production hosting required before PROD.
- Photography: DEV seed images are low-resolution crops of the design references; licensed photography required before PROD.
- Push: none; the in-app notification feed from the real backend is the source of truth.
