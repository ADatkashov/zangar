# Native capabilities matrix

## Device integration after #1001

Android DEV APK, emulator startup and iOS build and simulator launch passed for Client, Business, Pro and Control on #997 (85b8035, merged as 7db48ba). [iOS run](https://github.com/ADatkashov/zangar/actions/runs/52105494027) and [gate](https://github.com/ADatkashov/zangar/actions/runs/52105494045) passed after retrying runner allocation. No production domains, physical devices or distribution signing verified.

This table supersedes the corresponding historical entries. Partial means implementation without end-to-end acceptance. A dash indicates no change in this batch.

| Capability | Client | Business | Pro | Control | Remaining evidence |
|---|---|---|---|---|---|
| Android push permission | DEV | DEV | DEV | DEV | No decision at sign-in. Control settings passed 52142039471. Delivery pending. |
| Android photo recovery | Partial | Partial | Partial | Partial | Client DEV interruption scenario added. Verify consent, context and account changes |
| Verified links | Disabled | Disabled | Disabled | Disabled | Signed builds, published associations and real domains |
| Inbox shortcuts | Partial | Partial | Partial | — | Android 14 Client warm and cold passed (52142033132), Business and Pro warm only. Launcher UI pending. iOS device pending |
| Calendar | Partial | — | Partial | — | Android editor and iOS 17+ save/cancel |
| Share | Partial | — | — | — | iPad popover |
| Offline categories | Guest only | — | — | — | Restart offline and reconnect |
| Order stages | Android foreground only | — | — | — | Device privacy and delivery |

See [the roadmap](../roadmap/device-capabilities.md) for configuration and manual cases.

## 2026-12-27 · mobile P0 update

This section supersedes the historical snapshot below for these capabilities.
C = Client, B = Business, P = Pro, K = Control.

| Capability | C | B | P | K | Evidence and gaps |
|---|---|---|---|---|---|
| Passkey | DEV_VERIFIED | DEV_VERIFIED | DEV_VERIFIED | NOT_APPLICABLE | #984, virtual authenticators only, runs 52031644586 / 52032555436 / 52032557074. Physical enrollment, authentication and revocation still needed. |
| Push device permission | TESTED | TESTED | TESTED | TESTED | Shared zangar_push, explicit opt-in, silent checks on resume. Verify actual prompts on clean installs, denial, settings return and delivery via FCM/APNs. |
| iOS project | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | Runner exists in all apps. All four simulator launches passed in #985, run 52015809819. |
| Android startup | TESTED | TESTED | TESTED | TESTED | #985 commit 53fee77, emulator smoke C 52015809765, B 52015809768, P 52015809763, K 52015809753. Does not exercise picker or notifications. |

## Historical snapshot

Plan: [ZANGAR_NATIVE_MOBILE_EXPERIENCE_PLAN.md](ZANGAR_NATIVE_MOBILE_EXPERIENCE_PLAN.md). Baseline: `main` @ `aa2c285`, 2026-12-20. Method: static code/config inspection only; **no device, emulator or CI run was used as evidence for any row**.

## Legend

Statuses: NOT_STARTED, PLANNED, IN_PROGRESS, PARTIALLY_IMPLEMENTED, IMPLEMENTED, TESTED, DEV_VERIFIED, DEVICE_VERIFIED, BLOCKED, NOT_APPLICABLE. IMPLEMENTED or higher requires attached evidence (test path, CI run id, capture, device log) — none is attached yet, so the highest status used below is PARTIALLY_IMPLEMENTED. "Partial" means code exists but is unverified or incomplete.

Apps: C Client, B Business, P Pro, K Control. Complexity (Cx) S/M/L/XL; Value (Val) H/M/L; Crit = security criticality H/M/L.

**iOS column.** No app has an `ios/` project (S2). "plugin OK" = the proposed plugin/API supports iOS in principle; every iOS cell is therefore design-only, and the effective iOS status of every row is NOT_STARTED / BLOCKED on the iOS foundation (row F1).

## Foundations

| ID | Capability | Apps | Android | iOS | Existing implementation | Deps | Backend | External | Owner | Cx | Val | Crit | Risks | Tests | Status | Next step |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| F1 | iOS projects | all | n/a | none | no `ios/` dir in any app | — | — | Apple account, APNs key, macOS CI | yes | L | H | H | Every iOS claim unverifiable; push/links/widgets blocked | none | BLOCKED | Owner provides Apple team + signing; then `flutter create --platforms=ios`, one app first |
| F2 | Release signing | all | needs keystore | needs profiles | `release` uses debug key (4 apps) | — | — | Play Console | yes | S | H | H | Not store-publishable, update key unrecoverable | none | NOT_STARTED | Task #2: CI-secret keystore, no secrets in Git |
| F3 | Permission declarations | all | manifest | Info.plist n/a | C: location+notif.; P: location+notif. (location used for route origin via `kunde_maps_sdk` `Geolocation`); B,K: notif. | kunde_maps_sdk | no | — | no | XS | M | M | SDK permission flow and FINE vs COARSE unverified | none | PARTIALLY_IMPLEMENTED | Task #1: verify SDK flow; no removal |

## Stage 1 — simple

| ID | Capability | Apps | Android | iOS | Existing implementation | Deps | Backend | External | Owner | Cx | Val | Crit | Risks | Tests | Status | Next step |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1.1 | Haptic feedback | all | `HapticFeedback` | plugin OK (same API) | `ZHaptics` in `zangar_design` (selection/success/error, 150 ms coalescing, never throws). Client: checkout validation error, order placed/failed, favourite toggle (service details, search, home). B, P, K not yet | Flutter SDK | no | — | no | S | M | L | Overuse; no native "success" type (medium impact); iOS/device feel unverified | `packages/zangar_design/test/haptics_test.dart` (3 tests, mapping/throttle/failure); call sites not asserted | PARTIALLY_IMPLEMENTED | Apply to Business accept/decline, Pro status steps, Control confirmations; verify on a device |
| 1.2 | Native share | C (B,P later) | `share_plus` | plugin OK | C service details `share.dart` | share_plus ≥11 | public-link contract | — | no | S | H | M | Leaking order data in links | unknown | PARTIALLY_IMPLEMENTED | Task #6: company/specialist/booking/invite, public links only |
| 1.3 | Clipboard | all | `Clipboard` | plugin OK | `ZClipboard.copy` in `zangar_design` (trims, refuses empty and JWT-shaped text, snackbar confirmation); used by Pro job address. K CSV export still calls `Clipboard` directly (bulk export, deliberately not migrated) | Flutter SDK | no | — | no | S | M | M | Duplicate toast on Android 13+ (accepted); new copy buttons on reference screens need design conformance | `packages/zangar_design/test/clipboard_test.dart` (4 tests); Pro suite green | PARTIALLY_IMPLEMENTED | Add order number / promo / link copy per screen with design review; verify on device |
| 1.4 | Phone/maps/external links | all | `url_launcher` | plugin OK | B: 2 `launchUrl` (https check in onboarding); no `<queries>` in manifests | url_launcher (B only) | no | — | no | S | H | M | Arbitrary scheme launch | none found | PARTIALLY_IMPLEMENTED | Task #5 allow-listed `ExternalLauncher` + `<queries>` |
| 1.5 | System settings links | all | permission/notification settings | plugin OK | `zangar_push` settings screen only; no deep link to OS settings | tiny channel or plugin (decide) | no | — | no | S | M | L | Plugin permission creep | none | PARTIALLY_IMPLEMENTED | Task #7 |
| 1.6 | System theme | all | `ThemeMode`, persisted in `app_settings` | plugin OK | all 4 apps `themeMode`; B styles system bars (`SystemChrome`) | Flutter SDK | no | — | no | S | M | L | Status/nav-bar contrast in C,P,K | goldens exist per app | PARTIALLY_IMPLEMENTED | Task #7 system bars for C,P,K; check persistence tests |
| 1.7 | Device capabilities | all | camera/biometric checks | plugin OK | none beyond `Geolocator.isLocationServiceEnabled` in C | local_auth later | no | — | no | S | M | L | Collecting identifiers | none | NOT_STARTED | Capability probe interface, no IDs |
| 1.8 | Network awareness | all | reachability to backend | plugin OK | per-screen retry (`async_view.dart` `retryLoad`), business 45 s auto-refresh | maybe connectivity_plus | `/health` or cheap authenticated ping | — | no | M | H | L | False "online" with Wi-Fi | partial (retry paths) | PARTIALLY_IMPLEMENTED | Task #8 |
| 1.9 | Native calendar | C, P | calendar intent / plugin | plugin OK | none | one plugin (to pick) | booking time/address payload | — | no | M | M | L | Calendar permission | none | NOT_STARTED | Add-to-calendar via system UI, client booking first |
| 1.10 | Quick actions | all | app shortcuts | plugin OK (UIApplicationShortcutItem) | none | quick_actions or Pigeon | no | — | no | M | M | M | Protected targets must pass auth | none | NOT_STARTED | Client 3 shortcuts via existing router/auth |
| 1.11 | In-app review | all | Play In-App Review | plugin OK | none | in_app_review | no | Store listing | no | S | L | L | Nagging, store policy | none | NOT_STARTED | After completed order; local rate limit |
| 1.12 | Accessibility basics | all | TalkBack | VoiceOver | Semantics/tooltips in all apps; `textScaler` handling in layouts; B splash honours reduce-motion; `ACCESSIBILITY.md`: screen-reader, focus, 200 % text, device checks NOT done | Flutter SDK | no | devices | no | M | H | L | Breaking owner references | `textScaler` tests not located | PARTIALLY_IMPLEMENTED | Task #9 audit per app |

## Stage 2 — convenience and security

| ID | Capability | Apps | Android | iOS | Existing implementation | Deps | Backend | External | Owner | Cx | Val | Crit | Risks | Tests | Status | Next step |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2.1 | OTP AutoFill (field hints) | all | `oneTimeCode` hint | plugin OK | C, B own fields; P, K via `zangar_phone_signin`; 6-digit server length preserved | Flutter SDK | no (ADR-009) | devices | no | S | H | M | Not verified on device | `native_sign_in_test` etc. (field-level only) | PARTIALLY_IMPLEMENTED | Device check; paste/autofill test |
| 2.2 | SMS Retriever / User Consent | all | SMS User Consent (no `READ_SMS`) | n/a (system) | none | small plugin or Kotlin | SMS must carry app hash | SMS provider | maybe | M | M | M | Privacy, provider format | none | NOT_STARTED | Evaluate after 2.1 device result |
| 2.3 | Secure storage | all | Keystore | Keychain | `SecureStore` interface; `flutter_secure_storage` in all apps and `zangar_push`; `allowBackup=false` | flutter_secure_storage ^11.2 | no | — | no | S | H | H | Keystore resets; secrets in logs | `InMemoryStore` in tests | PARTIALLY_IMPLEMENTED | Verify no iOS accessibility class misuse when iOS exists |
| 2.4 | Biometric app lock | all | BiometricPrompt | LAContext | none | local_auth | no | — | no | M | M | H | Must not replace server auth | none | NOT_STARTED | Convenience gate over existing session |
| 2.5 | Passkeys | C (B,P) | Credential Manager | ASAuthorization | Security screen lists WebAuthn credentials; adding is a browser-flow placeholder | Keycloak WebAuthn, credentials API | Identity | RP id / assetlinks | yes | L | M | H | Identity architecture | none | PARTIALLY_IMPLEMENTED | Wait for Identity ADR; no work now |
| 2.6 | Screen privacy | all | `FLAG_SECURE` | blur overlay | none | tiny channel | no | — | no | S | M | M | Blocks support screenshots | none | NOT_STARTED | Payments/documents screens first |
| 2.7 | Deep links / App Links / Universal Links | all | verified App Links | AASA | only custom OIDC schemes (`zangar://callback`, `zangar-business://`, `zangar-pro://`, `zangar-control://`) | app_links-style | return-to-action | Domain | yes | M | H | M | S4 scheme hijack | none | PARTIALLY_IMPLEMENTED | Needs domain; route via auth controller, keep guest mode |
| 2.8 | Session / device management | C (+others) | — | — | Client security screen: sign-in methods + sessions via Identity API | none | Identity | — | no | M | M | H | Revocation semantics | `security_test.dart` | PARTIALLY_IMPLEMENTED | Extend to B,P,K as needed |
| 2.9 | Trusted devices | all | — | — | none | — | Identity | — | yes | L | M | H | Depends on S8 stage | none | NOT_STARTED | After Play Integrity design |
| 2.10 | Local notifications / channels | all | 5 channels (main, orders, reminders, support…) | UNUserNotification | `zangar_push` creates channels, shows foreground messages | flutter_local_notifications ^23 | push contract ADR-012 | — | no | M | H | L | iOS permissions flow absent | package tests (not inspected) | PARTIALLY_IMPLEMENTED | Scheduled reminders; channel UI |
| 2.11 | Push (FCM) | all | FCM, `POST_NOTIFICATIONS` | APNs | `zangar_push`, outbox + worker, DEV Firebase project; docs: polling stays until device-verified | firebase_messaging ^17.2 | exists (V39/V40) | Firebase | iOS: APNs key | M | H | M | No device delivery proof; no iOS | package tests + CI | PARTIALLY_IMPLEMENTED | Device verification per app |
| 2.12 | Notification badges | C,B,P | launcher badge | app icon badge | none | — | unread count | — | no | S | L | L | OEM variance | none | NOT_STARTED | After 2.10 |
| 2.13 | Photo/file picker | all | image_picker | plugin OK | image_picker in all 4 (default quality/size) | image_picker ^1.2 | upload API | — | no | S | M | M | Over-sized uploads | picker faked | PARTIALLY_IMPLEMENTED | Combine with 2.14 |
| 2.14 | Photo compression + EXIF strip | C,B,P,K | decode/re-encode | same | none in app; server stripping unverified (S7) | small image lib or picker params | check server | — | no | M | H | M | Quality, GPS leakage | none | NOT_STARTED | Verify server first |
| 2.15 | QR scan / generate | all | camera | camera | none | scanner + qr lib | signed time-limited tokens | — | no | M | M | M | Camera permission | none | NOT_STARTED | After Stage 4 contract |
| 2.16 | Document scanner | B | ML Kit / intent | VisionKit | none | plugin | upload API | — | no | M | L | M | Size/licence | none | NOT_STARTED | Backlog |
| 2.17 | Location (foreground) | C | geolocator | geolocator | `checkout/location.dart`: service check, permission request on use, 15 s timeout | geolocator ^14.2 | address API | — | no | S | H | M | Denied-forever handling | `checkout` tests | PARTIALLY_IMPLEMENTED | Settings link (1.5) |

## Stages 3–9

| ID | Capability | Apps | Android | iOS | Existing implementation | Deps | Backend | External | Owner | Cx | Val | Crit | Risks | Tests | Status | Next step |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 3.1 | Crash reporting | all | yes | yes | none (no `onError` handlers) | provider TBD | no | provider | yes | S–M | H | M | PII in reports | none | NOT_STARTED | Task #10 interface; provider later |
| 3.2 | Performance monitoring | all | yes | yes | none | provider TBD | no | provider | yes | M | M | L | Cost | none | NOT_STARTED | With 3.1 |
| 3.3 | Remote config / flags | all | — | — | backend flags exist (Constitution 10); apps do not read them generally | — | existing flags | — | no | M | M | M | Stale flags | none | NOT_STARTED | Inventory current flag endpoints |
| 3.4 | Local DB / offline cache | all | SQLite | SQLite | none; Business keeps data on failed reload | drift/sqflite TBD | idempotency keys | — | no | L | H | M | Data loss, dup orders | none | NOT_STARTED | Design ADR first |
| 3.5 | Background sync/upload, retry queue | all | WorkManager | BGTaskScheduler | none | workmanager TBD | idempotent endpoints | — | no | L | H | H | OS limits, duplicates | none | NOT_STARTED | After 3.4 |
| 3.6 | Image cache | C | yes | yes | `cached_network_image` in 7 C files | cached_network_image | no | — | no | S | M | L | Disk growth | none | PARTIALLY_IMPLEMENTED | Extend to B/P if needed |
| 3.7 | In-app updates | all | Play Core | n/a | none | in_app_update | no | Play | yes | S | M | L | Store only | none | NOT_STARTED | After F2 |
| 3.8 | Edge-to-edge, predictive back | all | targetSdk-dependent | n/a | `compileSdk 37`; target from Flutter; no explicit opt-in | Flutter SDK | no | — | no | M | M | L | Layout overlap | none | NOT_STARTED | Per-app capture |
| 3.9 | Adaptive layout, tablets, foldables | all | — | — | partly (width breakpoints in B) | — | no | devices | no | L | M | L | Design refs are phone-only | none | PARTIALLY_IMPLEMENTED | Owner design needed |
| 4.1 | Background / live location, ETA, geofence | P→C | foreground service | background modes | none beyond one-shot GPS for the route in Pro (`job_map_screen.dart`) | geolocator + service | tracking API | Maps | yes | XL | H | H | Privacy, battery, stop-on-complete | none | NOT_STARTED | Contract + ADR |
| 4.2 | Interactive notifications | all | actions | categories | tap routing only (`getInitialMessage`, `onMessageOpenedApp`) | — | idempotent action API | — | no | L | M | H | RBAC/state race | none | PARTIALLY_IMPLEMENTED | Backend contract first |
| 4.3 | QR flows | all | — | — | none | see 2.15 | signed tokens | — | no | L | M | H | Replay | none | NOT_STARTED | After 2.15 |
| 5.1 | Widgets, Live Updates, Live Activities, Spotlight/App Intents | all | Glance/AppSearch | WidgetKit/ActivityKit | none | native Kotlin/Swift (+Pigeon) | summary API | — | no | XL | M | M | Lock-screen privacy; needs iOS | none | NOT_STARTED | After F1 and Stage 4 |
| 6.x | Voice, video, STT/TTS, OCR, contacts, VoIP, masking | all | — | — | none | per feature | per product | providers | yes | L–XL | L–M | M | No product scenario | none | NOT_STARTED | Only on demand |
| 7.x | Apple/Google Pay, wallets, loyalty, QR pay, NFC | C | — | — | none (PSP selection doc only) | PSP SDK | ADR 013 | PSP/merchant | yes | XL | M | H | Legal (KZ) | none | BLOCKED | Owner + PSP decision |
| 8.x | Play Integrity, App Attest, risk auth, device trust, audits | all | yes | yes | none | Google/Apple APIs | verify endpoints | GCP/Apple | yes | XL | M | H | False positives | none | NOT_STARTED | After F1/F2 |
| 9.x | AR, on-device ML, watch apps, assistants, Bluetooth | — | — | — | none | — | — | — | — | — | L | — | No product need | none | NOT_APPLICABLE | Backlog only |

## Cross-cutting

| Area | Status | Notes |
|---|---|---|
| Privacy | NOT_STARTED | No data-safety/privacy inventory exists; S7 is an input. Marketing consent screen exists in Client (`marketing_consent_test.dart`). |
| Mobile security audit | NOT_STARTED | Cleartext policy, R8/ProGuard, dependency CVEs not examined in this audit. |
| Battery/performance | NOT_STARTED | No measurements. |
| Device capabilities telemetry | NOT_APPLICABLE | Deliberately not collecting identifiers. |

## 2026-12-27 · device P0 follow-up

Use the [current roadmap](../roadmap/device-capabilities.md) for per-role scope and manual acceptance.
#985 merged at 945c3be. All four Android emulator and iOS simulator startup checks passed on 53fee77.
#988 push package tests passed on eef123c (36 tests, run 52068756412).

| Capability | Client | Business | Pro | Control | Evidence still required |
|---|---|---|---|---|---|
| Haptics | IMPLEMENTED | TESTED | IMPLEMENTED | IMPLEMENTED | Confirm one success impact after a real order action, no duplicate or background impact. |
| GPS | PARTIALLY_IMPLEMENTED | NOT_APPLICABLE | PARTIALLY_IMPLEMENTED | NOT_APPLICABLE | Manual override, approximate position, timeout and external route with GPS off. |
| Photo privacy | PARTIALLY_IMPLEMENTED | PARTIALLY_IMPLEMENTED | PARTIALLY_IMPLEMENTED | PARTIALLY_IMPLEMENTED | Inspect actual upload metadata and picker restoration after Android process death. |

Evidence for this update — #988 merged 43b851a, #989 merged c3d4367.
TESTED here refers to automated tests with platform doubles. See [per-app test runs and manual gates](../roadmap/device-capabilities.md).
Control phone OTP applies to DEV mobile only. Production Control uses browser login with password and TOTP.

### Android photo recovery and app lock

| Scenario | Client | Business | Pro | Control |
|---|---|---|---|---|
| Local session unlock #990 | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED | IMPLEMENTED |
| Android lost photo confirmation | IN_PROGRESS | IN_PROGRESS | IN_PROGRESS | IN_PROGRESS |

Real biometric enrollment changes and Android process death are unverified. See [roadmap](../roadmap/device-capabilities.md).
