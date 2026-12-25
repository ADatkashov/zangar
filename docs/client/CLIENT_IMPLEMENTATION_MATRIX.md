# ZANGAR Client — implementation matrix

Last updated: 2026-12-15. Baseline: main `0167187` (post #405 goldens fix-forward — main Client CI green again — and #411 tenge-glyph fix + checkout-details-to-ref-04; visual status per screen lives in `design/verification/client/MATRIX.md`, DESIGN_VERIFIED still pending device captures).
Sources: the owner's actual Client reference set in `design/home-services/client/` (51 JPEGs received 2026-12-12,
replacing the previous HS/FUT set; per-file mapping in that folder's README),
code inventory of `apps/zangar_client/lib`, `packages/zangar_design`, `packages/zangar_identity`,
`packages/zangar_phone_signin`, `apps/zangar_client/docs/{design,booking-contract-gap}.md`, CI/emulator evidence
recorded in `NEXT_TASK.md`, and `services/home-services/api/openapi.yaml`.

Statuses: `NOT_STARTED` · `IN_PROGRESS` · `UI_IMPLEMENTED` · `BACKEND_INTEGRATED` · `TESTED` · `MOCK_INTEGRATED` ·
`VERIFIED` · `BLOCKED`. "Verified" requires device/emulator evidence or owner device acceptance, not a widget test
alone. Mock data in owner screenshots is a separate artifact in `%TEMP%` during a session and is never committed.

## Queue (next work, in order)

1. **Finish DEV specialist-link verification** (PR #206 merge → dispatch `home-services-dev-specialist-link`) and
   update `NEXT_TASK.md`. This closes the last cross-app gap from the backlog, unrelated to Client screens.
2. **Stage 4 — auth presentation parity without touching Identity:** align splash/sign-in visuals to the references
   (logo, phone field with country prefix, passkey entry point if the native SDK supports it, safe-login note),
   keep the server-driven 6-digit OTP cells. Decision needed: welcome carousel + registration/city-picker screens
   as pre-auth steps, or keep direct sign-in and collect name/city after first login (current behaviour).
3. **Stage 5 remainder:** dedicated Favorites screen (services tab exists as toggles/backend; masters/discounts tabs
   need product decisions), search filters/sort and masters/companies search (need consumer read APIs).
4. **Stage 9 — payments:** server-side `PaymentProvider` contract with a DEV/TEST-only mock implementation
   (success/declined/pending/timeout/retry/cancel/full+partial refund, idempotent intents, webhook-shaped events),
   payment screens (pay, methods, history), then a real PSP integration as a separate owner-approved step.
   Never fake a successful charge outside DEV/TEST.
5. **Threads:** dispute-details thread and support thread replies + attachments (photos at minimum; PDF/video per
   reference) — needs backend message/attachment endpoints; chat with the master stays out unless contracted.
6. **Account security:** session/passkey listing and revocation, change-phone, delete-account — needs Identity-facing
   backend endpoints and a data-retention decision; legal texts (terms/privacy URLs) are owner-supplied config.
7. **Visual sweep:** emulator captures of every screen below vs references (light/dark, 320dp, 200% text), owner
   device acceptance for orders screens 8–10 (APK from main `7126111` pending), then a fresh DEV APK + SHA-256.

## Auth and onboarding

| ID | Screen (reference) | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| AUTH-01 | Splash (gem, wordmark, tagline, loading dots) | `shell/splash_screen.dart` + `ZangarSplashBackdrop`; shown while `SignInPhase.restoring` | n/a (no backend) | UI_IMPLEMENTED | `splash_test.dart`; visual compare in `design/verification/client/screen-01-splash/` (headless, 3 rounds; status in `docs/production/client/SCREEN_STATUS_MATRIX.md`: VISUAL_VERIFIED) | Reference pager dots are the loading indicator; DEV/device capture pending an APK from merged main |
| AUTH-02 | Welcome carousel (house illustration, RU switch) | `shell/welcome_screen.dart`: 3-slide PageView (sparkle mark, icon medallions, dots), Continue / Sign-in / Register shortcuts, RU→KK→EN chip; shown once per install (persisted in AppSettings, store-backed builds only) before the sign-in screen | n/a (presentation; sign-in/registration unchanged — phone OTP creates the account server-side) | UI_IMPLEMENTED | `welcome_test.dart` (paging + finish paths, language cycle, seen-flag persistence) | Slide 1 now draws the reference house (violet roof, warm windows, bushes, five floating service tiles) in flat vector style over lavender waves, headline above the artwork like the reference; slides 2–3 keep icon medallions. Splash (AUTH-01) rebuilt to ref 24: deep-violet gradient with soft light waves, saturated sparkle, tagline. Both compared on a local emulator harness (fake/no-auth presentation); DESIGN_VERIFIED pending a healthy GH capture run |
| AUTH-03 | Phone entry (+7 / KZ flag) | `ui/sign_in_screen.dart` `_phoneForm`, native via `zangar_identity` + `auth/phone.dart` (ADR-009); **Guest Mode**: a signed-out launch lands on the shell (public reads anonymous, API 1.36.0), sign-in is asked only by protected actions via `AuthGuard` (reason sheet, resume-after-login for order/favourite/orders/notifications; cancel loses nothing) and from the guest profile | Keycloak OTP, `zangar-client`, PKCE S256 | BACKEND_INTEGRATED | `native_sign_in_test`, `auth_controller_test`, `guest_test.dart` (guest landing, guest profile, guard cancel + resume into orders, sign-out -> logged-out -> guest); emulator sign-in captures run via browser fallback script | centered sparkle hero, +7 prefix adornment and compact safe-login note added (stage 4 slice 1, owner-selected logo); no passkey button in native form (SDK has no passkey API); browser is announced fallback only |
| AUTH-04 | SMS code (4 boxes in reference) | `_SmsCodeField`: server challenge length (**6** on DEV), digits-only, full paste, `oneTimeCode` autofill, numeric keyboard, adaptive cell width, resend timer, change-phone | OTP verify/expiry/resend enforced server-side | BACKEND_INTEGRATED | `native_sign_in_test` (wrong/expired/resend/rate-limit states) | Reference 4 boxes is a mock — never change backend to 4 (see AGENTS.md). Native-screen screenshots still to capture in stage 4 |
| AUTH-05 | Registration (name, surname, city, agreement checkbox) | Partial: name collected later via profile name sheet; no pre-auth form | `PUT /me/profile` (name), user city | NOT_STARTED (as a flow) | profile tests | Agreement links need owner legal texts/URLs (config, like Business policy URLs) |
| AUTH-06 | City picker (photo-grid variant, owner-selected) | `shell/city_picker_screen.dart` (gradient tiles + icons, search, selected badge) opened from Home and Shell headers; selection reloads Home | `GET /me/geo/cities`, `PUT /me/profile/city` (backend PR #211), geo boxes per city | BACKEND_INTEGRATED | `city_picker_test` (grid/search/select, retry, save-error); backend `ProfileApiTest` cities/city tests | Banner, current-city card and section headings match the photo-grid reference; tiles use gradients/icons until licensed landmark photography is supplied server-side; new cities beyond the seeded six need geo boxes in a migration |

## Home, catalog, search

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| HOME-01 | Home (city, search, banner, categories, popular) | `shell/super_home.dart`, `home/*` | `GET /me/home`, favorites | BACKEND_INTEGRATED | Owner device + emulator light/dark captures (runs in NEXT_TASK) | City picker tap and master profile are known gaps; DEV photos are low-res crops |
| HOME-02 | Catalog list with category chips | `shell/catalog_tab.dart`, `catalog/*` | `GET /me/catalog/services`, category filter, ratings from published reviews | BACKEND_INTEGRATED | Emulator catalog/search captures; goldens | Reference shows category-level ratings; server now returns concrete services per category (#178) |
| HOME-03 | Search results (tabs Services/Masters/Companies, filters, sort) | `search/search_screen.dart`: query field (300 ms debounce, clear), Services/Masters/Companies tabs with server totals, services sort sheet (popular/price asc/desc/rating), city chip reusing the city picker, load-more paging, loading/error+retry/empty states; entered from the catalog search field submit with the current query carried over (a header icon button was tried and removed: it broke the catalog goldens and the compact checkout flow). Master/company cards are informational (no profile screens exist — no fake navigation) | `GET /me/catalog/services?sort=` (existing), `GET /me/catalog/masters`, `GET /me/catalog/companies` (API 1.30.0, PR #237) | BACKEND_INTEGRATED | `search_test.dart` (controller tab/sort/reset/rollback, HttpBackend wire, screen tabs+sort sheet+debounce, catalog entry honest error state); catalog inline search emulator-verified earlier | Price/rating filter chips from the reference are not built (no such API parameters — sort only); emulator capture of the new screen pending the lane-A script |
| HOME-04 | Service details (gallery, benefits, included works, master card) | `service_details/*` | `GET /me/catalog/services/{id}` | BACKEND_INTEGRATED | Owner device screenshots; emulator `verify_details` | Master profile screen absent (card chevron hidden); share sends text only (no public link) |
| HOME-05 | Favorites (heart toggles; dedicated screen w/ Masters/Discounts tabs) | Toggles in Home/catalog/details via `home_controller`; dedicated `favorites/favorites_screen.dart` (service cards with rating/price, optimistic heart removal with rollback, empty/error/retry states) entered from the catalog header heart and the profile menu | `GET /me/favorites` (API 1.29.0: caller's active favourites, newest first, catalog item shape; no migration — `user_favorite` + grants already existed), `PUT|DELETE /me/favorites/{id}` | BACKEND_INTEGRATED | Backend `HomeApiTest` favourites-list cases (own-only, newest first, inactive drops out, business 403) + `ContractDriftTest` recount after the pro-workspace merge; client `favorites_test.dart` (controller rollback, wire format, screen states); toggle persistence after restart emulator-verified earlier | Masters/Discounts tabs from the reference are NOT built: no such data exists in the contract and counts are not faked. Emulator capture of the new screen pending the lane-A script |

## Checkout

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| CO-01 | Details (date/time slots, description, photos, urgent, materials) | `checkout/details_screen.dart` + controller | Slots, order photos (presigned, ≤5, 24h purge), server price snapshot | BACKEND_INTEGRATED | Emulator `verify_checkout` reached placed screen over multiple runs | Client tiles now KUNDE Maps SDK (MapLibre/PMTiles); geo search/reverse Nominatim-or-KUNDE behind the server seam - production hosting needed before PROD |
| CO-02 | Address (map point, entrance/floor/apartment, comment, save) | `checkout/address_screen.dart`, `address_map.dart` | Geo reverse/search, city boxes, saved addresses with point | BACKEND_INTEGRATED | Widget/controller/wire tests incl. goldens | Android location-permission prompt not yet exercised on a device |
| CO-03 | Confirmation (summary rows, editable description/photos, price note) | `checkout/confirm_screen.dart` | Draft (`order_draft`), idempotent create | BACKEND_INTEGRATED | Goldens light/dark | Reference variant shows category-level "from ₸5 000, exact price after inspection"; implemented flow uses service snapshot — keep server truth |
| CO-04 | Order placed (next steps timeline) | `checkout/order_placed_screen.dart` | Order number `Z-100001…` sequence | BACKEND_INTEGRATED | Emulator reached placed with real numbers | Restart persistence + open-order-from-placed not device-verified (CI emulator losses, see NEXT_TASK) |

## Orders lifecycle

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| ORD-01 | My orders (tabs, cards, progress) | `orders/orders_screen.dart` | `GET /me/orders` (tab/q/cursor, counts) | BACKEND_INTEGRATED | Emulator captures 48835817654 light+dark; owner device acceptance pending | Second reference variant ("All" tab, price on card, HS-#### numbers) conflicts with implemented/server `Z-` numbers — keep implemented design unless owner re-decides |
| ORD-02 | Order history (timeline, stage photos, documents) | `orders/order_history_screen.dart` | Order events/actions/photos/documents | BACKEND_INTEGRATED | Emulator history + scrolled captures | Gaps: photo full-screen view and document view not captured; completion act is always `not_issued` server-side |
| ORD-03 | Estimate approval (lines, materials photos, confirm/discuss) | `orders/estimate_screen.dart` | Estimate propose/approve/reject/withdraw; pending estimate blocks completion | BACKEND_INTEGRATED | Orders tests + emulator fixtures (approved estimate in completed orders) | "Discuss changes" maps to dispute/support paths today; no estimate comment thread |
| ORD-04 | Work result (before/after photos, master comment, quality checkbox) | Completion block inside order history | `confirmCompletion` action, completion confirmation timestamp | BACKEND_INTEGRATED | Orders widget tests | Full-screen photo viewer (expand icons in reference) is the known gap |
| ORD-05 | Reschedule (new date/time pickers, reason) | History reschedule sheet (`order_sheets.dart`, slot picker) | `POST /booking-requests/{id}/reschedule` (slot; no reason field) | BACKEND_INTEGRATED | Orders tests | Reference is a separate screen with reason text + "master confirms" note; flow differs — align in stage 7 if owner wants parity |
| ORD-06 | Cancel (radio reasons, comment, free-cancel note) | Cancel sheet in orders | Cancel with optional reason | BACKEND_INTEGRATED | Emulator cancelled order with reason captured | Reason taxonomy in reference (4 options) vs free-text today — align if needed |
| ORD-07 | Contact master | Button routes to support request | Support requests | UI_IMPLEMENTED | Orders tests | No chat/calls in backend contract — deliberately not faked |
| REV-01 | Review (stars, criteria, text, photos) | `orders/review_screen.dart` | Review create/publish rules; criteria `punctual/quality/tidy`; ≤5 review photos | BACKEND_INTEGRATED | Emulator pre/post-rate captures | Sent/published-review states not captured yet; "Master profile" button in reference has no target screen |

## Payments (stage 9 — mock first, real PSP later)

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| PAY-01 | Pay order (agreed amount only, methods, pay button) — `mode=online` only; direct mode per `docs/payments/DIRECT_PAYMENT.md` (`direct_payment_test`) | `payments/payment_screen.dart` + `payments_api.dart`, entry from order history after confirmation | Payment intents API 1.26.0 (PR #216, deployed; mock provider) | MOCK_INTEGRATED | `payments_test` (success, declined+retry); backend `PaymentsApiTest` | Charge moment: after completion confirmation (owner decision 2026-12-12); real PSP replaces `MockPaymentProvider` behind the same API |
| PAY-02 | Payment methods (saved cards, Kaspi/Halyk/Apple Pay/Google Pay) — `mode=online` only; direct mode per `docs/payments/DIRECT_PAYMENT.md` (`direct_payment_test`) | `payments/payment_methods_screen.dart` (list/add/delete, mock note) | Mock saved-methods API (seeded Kaspi/Halyk/card test entries) | MOCK_INTEGRATED | `payments_test` (add/delete) | Real wallets/cards need PSP tokenization contracts |
| PAY-03 | Payment history / autopay / refunds | `payments/payment_history_screen.dart` (status badges, refunded totals) | `GET /me/payments`, Control refund (PR #216) | MOCK_INTEGRATED | `payments_test` (history rows); backend refund tests | Autopay and receipt details follow with a real PSP; declined/pending/timeout/cancel states come from the server intent status |

## Disputes and support

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| DISP-01 | Open dispute (reasons, description, photo/video) | History dispute action + sheet | Dispute create; Control moderation/resolution | BACKEND_INTEGRATED | Fixtures dispute visible in Control; orders tests | Video attachments not supported (photos only in storage contract today) |
| DISP-02 | Dispute details (stepper, photos, message thread, cancel dispute) | `disputes/thread_screens.dart` (`DisputeThreadScreen`): order header + status badge, description, resolution, message thread with photo thumbnails/full-screen viewer, composer with photo upload (≤5, reserve/PUT/confirm), withdraw dispute behind a confirmation; entered from order history (`history-dispute-open`/`history-dispute-thread`) for every dispute status | Thread API 1.27.0 (PR #225, V22): `GET|POST /booking-requests/{id}/disputes/{disputeId}/messages`, thread photos reserve/confirm/view, `POST .../cancel` | BACKEND_INTEGRATED | `threads_test.dart` (controller: replaying retry, photo attach, 409 freeze, cancel; HttpBackend wire; widgets: send + photo, withdraw freezes composer, resolved shows resolution) | Reference master messages and the 4-step stepper are deliberately NOT faked (contract: consumer <-> Control thread only; intermediate states are not server facts); no response-time promise is shown; video attachments unsupported (photos only) |
| SUP-01 | Support hub (create, my appeals, FAQ, call/WhatsApp/email tiles) | `shell/support_screen.dart`, `support_center.dart` | Support requests CRUD-ish (create/list/detail) | BACKEND_INTEGRATED (core) | `support_test` | FAQ answers exist honestly in-app (no pushed replies); phone/WhatsApp/email quick-help targets are owner-supplied config, not wired |
| SUP-02 | Create appeal (topic, description ≤1000, ≤5 files JPG/PNG/PDF ≤10MB) | Support form (topic/message) | Support create; thread photos reserve against an existing request | BACKEND_INTEGRATED (text) | `support_test`, fixtures support question in Control | Attachments on thread replies are implemented (SUP-04); attaching at creation is not possible in the contract (photos reserve against an existing request id), so the create form stays text-only; PDF/video unsupported (images ≤10MB only) |
| SUP-03 | My appeals (status tabs+counts, cards) | Support list | Support list | BACKEND_INTEGRATED | `support_test` | Presentation/counts may differ from reference; verify in visual sweep |
| SUP-04 | Appeal details (correspondence thread, closed banner, reply) | `disputes/thread_screens.dart` (`SupportThreadScreen`): request card, opening message, correspondence with photo thumbnails/viewer, reply composer with photo upload (a reply reopens the request server-side); opened by tapping a request card in the support hub, which reloads afterwards | Thread API 1.27.0 (PR #225, V22): `GET|POST /me/support-requests/{id}/messages`, thread photos reserve/confirm/view | BACKEND_INTEGRATED | `threads_test.dart` (widget: opening + answer + reply; controller + wire tests shared with DISP-02) | The mirrored `reply`/`answered` fields in the hub list remain the last-answer summary; the thread is the source of truth |

## Notifications and profile/settings/security

| ID | Screen | Implementation | API / backend | UI | Tests / screenshots | Remarks |
|---|---|---|---|---|---|---|
| NTF-01 | Notification center (tabs, date groups, unread dots) | `shell/notifications_screen.dart`, `notification_center.dart` | Notification feed, read/clear badge | BACKEND_INTEGRATED | `notifications_test` (count, list, clear, empty/error honest states) | Feed is in-app only; reference bottom nav sometimes adds a 5th Notifications tab — implemented nav has 4 tabs |
| NTF-02 | Push notifications | — | — | NOT_STARTED | — | Needs push provider (FCM) + device tokens; in-app feed remains source of truth meanwhile |
| PROF-01 | Profile hub (person card, tiles, menu) | `shell/profile_tab.dart` (name card, Addresses/Settings/Support, refresh, logout) | Profile load/save (name), session refresh | BACKEND_INTEGRATED | `profile_test` | Wallet, favorites/orders tiles, security tiles from reference absent (see PAY/SEC rows); logout currently immediate, no confirmation dialog |
| PROF-02 | Edit profile (name/surname, verified phone, language row) | Name edit bottom sheet (`_NameForm` → profile save) | Profile name | UI_IMPLEMENTED (name only) | `profile_test` | Separate surname field, verified-phone display, avatar upload NOT_STARTED |
| PROF-03 | My addresses (labelled cards, select, overflow menu) | `shell/addresses_screen.dart`, `address_book.dart` sync | Addresses CRUD with point/labels | BACKEND_INTEGRATED | `address_sync_test` | Label icons/menu/sheet presentation to align in visual sweep |
| PROF-04 | Add address (map search, apt/entrance/floor, comment, primary toggle) | Checkout address flow (same fields) | Geo + address create | BACKEND_INTEGRATED | Checkout tests | Standalone add-from-list presentation partial vs reference bottom sheet |
| SET-01 | Settings: language (flags, save) | `shell/settings_screen.dart` segmented control + sign-in switcher (immediate) | Local settings (keystore-backed in real app) | UI_IMPLEMENTED | shell/settings widget tests | Dedicated flag screen is presentation-only difference |
| SET-02 | Settings: theme (light/dark/system cards) | Settings segmented control; design tokens light/dark + system brightness | Local settings | UI_IMPLEMENTED | Dark-mode and overflow tests | Preview cards in references show future multi-service home — out of Home Services scope |
| MKT-01 | Marketing consent (push opt-in, quiet hours, weekly limit) — **no owner reference exists** | `marketing/consent_screen.dart` + `consent_controller.dart` + `consent_api.dart`, entry row «Рассылки и акции» in the settings hub; composed from the settings-hub vocabulary of refs 34/37 (cards, radii, violet accent, centred header) | `GET/PUT /api/v1/me/marketing/consent` (opt-in, default off; Home Services PR #670) | IN_PROGRESS | `marketing_consent_test.dart` (controller, wire format, screen states, RU/KK/EN) — CI result is the evidence; **no visual comparison done** | Deviation recorded: the 51 references contain no consent screen, so there is nothing to compare against; a before/after capture and an owner decision on the layout are still needed before this row can rise. Only push is offered (SMS/email consent exists in the API but nothing sends them). Order notifications are independent of this consent. Not wired: Android channel `zangar_marketing` registration, the consent prompt at first launch. KK copy unreviewed |
| SEC-01 | Security hub (sign-in methods, passkey, devices, change phone) | `security/security_screen.dart` from the profile menu: sign-in methods (phone OTP row + passkey rows), active devices; honest unavailable state when the seam is not provisioned | Interim HS seam `GET /me/security/credentials` (API 1.33.0, PR #249); the lane-D design note below prefers an Identity SPI resource as the target transport — screens depend only on `SecurityApi`, so the transport can be swapped without screen changes. Phone change reuses the existing browser required-action flow (no new backend; not yet linked from the hub) | BACKEND_INTEGRATED | `security_test.dart` (controller, wire, screens, profile entry) | Seam disabled until the service-account client is provisioned into the HS service env (follow-up); add-passkey is Phase 2 (browser fallback, no SDK support) |
| SEC-02 | Passkey list (devices, add passkey) | Passkey rows in the security hub (label/created date, remove with confirmation); empty state when none | `GET /me/security/credentials`, `DELETE /me/security/credentials/{id}` (password-type credential refused server-side, 409) | BACKEND_INTEGRATED | `security_test.dart` + backend `AccountSecurityApiTest` | Add-passkey not built (Phase 2, browser flow; SDK has no WebAuthn API) |
| SEC-03 | Active devices (sessions, terminate, terminate all others) | Session rows (current badge, client ids, IP only as returned by the server, started/last-access), terminate one (confirm), terminate all others (confirm, keeps current sid) | `GET /me/security/sessions`, `DELETE .../sessions/{id}`, `DELETE .../sessions` (API 1.33.0) | BACKEND_INTEGRATED | `security_test.dart` + backend `AccountSecurityApiTest` (own-only, sid semantics) | No geo/IP-derived location is shown (server returns no geo); emulator capture pending lane A |
| SEC-04 | Logout confirmation + logged-out screen ("До новых встреч") | Profile logout asks via confirmation dialog (cancel keeps the session untouched; confirm clears local profile/notifications/support/addresses cache, then signs out); a real sign-out lands on the dedicated logged-out screen ("До новых встреч") with a sign-in-again action instead of dropping straight back to the phone form | `zangar_identity` logout/session clear | BACKEND_INTEGRATED | `ui_test` full path (cancel = no logout call, confirm = signed out), `shell_test` sign-out clears the address book, `welcome_test.dart` logged-out screen | Emulator capture pending the lane-A script |
| SEC-05 | Delete account (warning list, irreversible checkbox) | — | No deletion endpoint; retention undecided | NOT_STARTED | — | Owner/legal decision required (what happens to order history, reviews, disputes, Identity user) |
| LEG-01 | Terms / privacy / about (version row) | Env label only in profile footer today | Business policy config exists for Business onboarding only | NOT_STARTED | — | Owner supplies approved texts/URLs (consumer `zangar.consumer.policy.*` config to add when ready) |
| STATE-01 | Offline screen (retry, network settings) | `ZOfflineState` component + per-screen honest error/stale states | n/a | UI_IMPLEMENTED (per-screen) | Widget tests per screen | Dedicated full-screen offline presentation NOT_STARTED — minor |
| STATE-02 | Empty orders ("no orders yet", choose service) | Orders empty states | Orders list | UI_IMPLEMENTED | Orders tests (empty states) | Illustration/tab variant ("All") differs — see ORD-01 decision |

## Account Security design note (lane D, 2026-12-13)

Status: **design only — no code yet.** SEC-01/02/03/05 stay `NOT_STARTED` until Phase 1 below lands; SEC-04 is done except its dedicated logged-out presentation.

### Verified facts (from the platform, not assumed)

- Sessions are manageable server-side today (`platform/identity/tests/test_sessions.py`: list a user's sessions, end one, end all, forced logout, refresh revocation — against real Keycloak), but **no user-facing endpoint is exposed** to apps.
- Safe phone change exists as a native required action (`ZANGAR_CHANGE_PHONE`, `test_phone_change.py`: proof of possession of the NEW number, no takeover of another account's number, other sessions ended) — reachable through the browser flow today.
- WebAuthn/passkeys are configured realm-side (passwordless policy in `realm.json`), and admin passkey MFA works; the Flutter SDK has **no** passkey API (`packages/zangar_identity` README, not-done list).
- The stock Account Console and account REST clients are **deliberately disabled** in realm-as-code (`builtinClients.account-console/account`, `enabled: false`): they ignore per-client browser flows, and `test_account_console.py` proves both stay unreachable even with a valid session. Re-enabling them as-is is not an option.
- Phone/email identity lives in Keycloak (ADR-007); Home Services holds only `user_profile` (display name/city) and owner-scoped addresses/favorites.

### Decision: account security is an Identity-platform feature, not a Home Services feature

Sessions, credentials and phone are Identity-owned data. Building them in `services/home-services` (the old lane-D file claim, incl. a V25 migration) would duplicate IdP state, need a confidential client with admin powers in a business service, and break ADR-007 independence. **Correct lane shape:** `platform/identity/**` (new user-scoped account resource in the identity SPI, next to `NativeAuthResourceProviderFactory`) + `packages/zangar_identity/**` (SDK methods) + `apps/zangar_client/lib/security/**` (screens). No Home Services migration is needed for SEC-01/02/03; V25 stays unclaimed unless HS-side account-data work is separately approved.

Proposed endpoints (authenticated by the caller's own access token; `sub` only from the token, never from a path/body id; clients limited to the four app clients):

- `GET /realms/{realm}/zangar-account/sessions` — own sessions (client, started/last-access, IP/user-agent **only if Keycloak actually returns them**; no mocked geo).
- `DELETE /realms/{realm}/zangar-account/sessions/{sid}` and `POST …/sessions/revoke-others` (keeps the current session; requires a recent `auth_time`, otherwise step-up via browser re-auth).
- `GET /realms/{realm}/zangar-account/passkeys` — own WebAuthn credential metadata (label/created/last-used), never key material.

Phasing: **Phase 1** read-only lists + session revoke (SPI + SDK + hub screens with honest empty/error states). **Phase 2** passkey add via the existing browser fallback (SDK has no passkey support; in-app WebAuthn is a separate SDK decision). Phone change ships as an in-app entry into the existing required-action browser flow — no new backend.

Security requirements: rate-limit account endpoints; audit events carry actor subject only (no IPs beyond what Keycloak returns, no PII); `403` for cross-user attempts is indistinguishable from `404`; step-up (recent auth) required for revoke-others and credential listing of sensitive metadata; all of it covered by real-Keycloak integration tests in the style of `test_sessions.py` before any UI claim.

### SEC-05 delete account — blocked on an owner/legal decision (no code yet)

Options to decide explicitly: (A) delete the Keycloak user and **anonymize** Home Services rows (tombstone `consumer_subject`, drop profile/addresses/favorites) while retaining order/review/dispute/payment aggregates; (B) disable + retain everything. Open questions for the owner/legal: retention periods for orders, reviews, disputes and payment records; what happens to a linked partner membership/specialist subject if a business/pro account is deleted (recommend: operator-handled only, never self-serve in MVP); export-before-delete duty. Until this is recorded, SEC-05 remains NOT_STARTED and no endpoint is built.

Acceptance for Phase 1 (when scheduled): SPI unit + real-Keycloak integration tests green, SDK methods with contract tests, security screens in RU/KK/EN light/dark with real captures via lane A mechanism, drift check clean after realm changes.

## Cross-reference inconsistencies (owner decisions recorded, defaults chosen)

- Logo (owner decision 2026-12-12): sparkle mark on splash/auth surfaces (implemented as `ZangarSparkleMark`); slanted-Z `ZangarLogo` remains the in-app header mark — unify brand assets in a later design pass (needs Linux golden regeneration).
- Payment timing (owner decision 2026-12-12): charge only **after** the client confirms completion (stage 9 contract to implement accordingly; pay-before-visit variant rejected).
- City picker (owner decision 2026-12-12): photo-grid variant. Needs backend work first: a cities list endpoint and saving the user's city (today: single city box via `/me/geo/city`, profile PUT is name-only, Home reads the stored city).
- Welcome carousel / registration (agent decision per owner delegation): keep direct sign-in for MVP, collect name/city post-login; revisit only if the owner prioritises the pre-auth flow.
- Bottom navigation: 4 tabs (implemented) vs 5 with Notifications; tab order swaps in some references. Keep 4-tab implemented nav.
- Orders: "All" tab + price-on-card + `HS-####` variant vs implemented tabs/cards with server `Z-` numbers — keep server truth.
- OTP: 4 boxes in references vs strict 6-digit server OTP — server wins (AGENTS.md).
- City picker: two variants (photo grid vs radio list) — choose one at stage 4.
- Payment naming/timing: Kaspi.kz vs Kaspi Pay; pay-before-visit vs pay-after-completion — resolve at stage 9 with owner + PSP.
- Multi-service previews (Taxi/Food/Shopping tiles in theme cards) — future verticals, out of Home Services MVP scope per MASTER_STRATEGY.

## Mock inventory (explicit, DEV/TEST only)

- Identity SMS: fake SMS provider on DEV (fixed test numbers/code via `DEV_TEST_LOGIN_CODE` in workflows only).
- Maps/geocoding: client map renders on the KUNDE Maps SDK (`kunde_maps_sdk`, MapLibre + self-hosted KZ PMTiles, DEV platform URLs by default; production URLs via `KUNDE_*_URL` dart-defines). Address search/reverse stays behind the Home Services geo seam (city-box limited, rate-limited, cached): public Nominatim/OSRM demo by default, KUNDE platform when `ZANGAR_GEO_KUNDE_*_URL` env is set (ADR-010, PR #260). Production tile/search hosting (self-hosted, benchmarked) is still required before PROD.
- Photography: DEV seed images are low-resolution crops of design references — real licensed photos required before PROD.
- Payments: none yet; stage 9 adds a server-side mock provider usable only when environment is DEV/TEST and provider=mock is configured. PROD must refuse to simulate charges.
- Push: none; in-app notification feed from the real backend is the current source of truth.
