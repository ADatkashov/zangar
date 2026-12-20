# ZANGAR Native Mobile Experience — long-term plan

Status: PROPOSED by an agent, awaiting owner agreement. Not an approved strategy change.
Correction 2026-12-20: finding S3 ("unused Pro location permissions") was wrong and is withdrawn, see §2.4.
Baseline audited: `main` @ `aa2c285` (2026-12-20), no open PRs at audit time.
Companion: [NATIVE_CAPABILITIES_MATRIX.md](NATIVE_CAPABILITIES_MATRIX.md) (per-capability status and evidence).

This is a separate long-term direction. It does **not** replace `ROADMAP.md`, `MASTER_STRATEGY.md` or the product roadmap, and changes no approved business, product or independence boundary (Constitution 10, 12, 13). Flutter stays the primary technology; Kotlin/Swift only where the Flutter API is insufficient.

## 1. Principles

1. Small steps, simple to complex, low risk to high risk. One capability per PR, no mass dependency additions.
2. Reuse first (existing packages, Identity, push), add second.
3. Complexity, product value and security criticality are rated separately. A critical security defect is never postponed because it is hard.
4. Permissions are requested at the moment of use, never at first launch. Minimum Android permissions; no collection of device identifiers.
5. Every feature: Android **and** iOS, ru/kk/en, light/dark, design system and owner references, real backend APIs, guest mode of Client preserved, no Home Services/Beauty regression.
6. Identity is untouched: Keycloak, 6-digit OTP (ADR-009, AGENTS.md "Phone OTP length"). Local biometrics never replaces server authorization; no token-protection weakening; never request read-all-SMS.
7. Evidence-based statuses only (see matrix). An Android build is no evidence for iOS. Required CI gate is never bypassed.
8. Background work is best-effort under OS limits; sync must be idempotent (no duplicate orders or financial operations).

## 2. Audit summary (main @ aa2c285)

Method: read AGENTS.md, CONSTITUTION.md, MASTER_STRATEGY.md, ROADMAP.md, NEXT_TASK.md, ADR 009/012, `docs/push-notifications-plan.md`; inspected the four `apps/*` pubspecs, `AndroidManifest.xml`, `MainActivity.kt`, `build.gradle.kts`, shared `packages/*`, and grepped `lib/` for each capability. Counts are file-level greps, not device tests. Nothing was run on a device.

### 2.1 What the phone platform already provides

| Area | Client | Business | Pro | Control |
|---|---|---|---|---|
| Push (FCM + local notif., 5 Android channels) | yes (`zangar_push`) | yes | yes | yes |
| Secure storage (Keystore via `flutter_secure_storage`) | yes | yes | yes | yes |
| Native phone sign-in + web-auth callback (custom scheme) | `zangar://callback` | `zangar-business://` | `zangar-pro://` | `zangar-control://` |
| OTP field autofill hint (`oneTimeCode`) | yes | yes | yes (shared pkg) | yes (shared pkg) |
| Theme mode light/dark/system, persisted | yes | yes | yes | yes |
| Text-scale-aware layouts | yes | yes | yes | yes |
| Semantics labels / tooltips | yes | yes | yes | yes |
| Image picker | yes | yes | yes | yes |
| GPS (geolocator, address at checkout) | yes | — | — | — |
| Share sheet (`share_plus`) | service details only | — | — | — |
| Clipboard | — | — | job address | CSV export |
| url_launcher | — | yes (2 places) | — | — |
| Haptics | checkout only (2 `selectionClick`) | — | — | — |
| Reduce motion | — | splash only | — | — |
| System bars styling | — | yes | — | — |
| Cached images | yes | — | — | — |
| Maps (kunde_maps_sdk / MapLibre) | yes | yes | yes | yes |

Native code: one-line `MainActivity : FlutterActivity()` per app. No custom Kotlin/Swift, no Pigeon.

### 2.2 Missing (no code found)

iOS project; biometric app lock; passkey registration (only a browser-flow placeholder; the security screen lists existing WebAuthn credentials); SMS Retriever; app/universal links; quick actions; calendar; app review; connectivity awareness (only per-screen retry buttons); local DB / offline-first; background tasks (no WorkManager/BGTaskScheduler); crash reporting (no `FlutterError.onError`/`runZonedGuarded`); remote config/feature flags in apps; QR; document scan; photo compression/EXIF strip (picker called without size/quality); `FLAG_SECURE`; Play Integrity / App Attest; widgets; Live Activities; notification actions; badges.

### 2.3 Partial

Push (Android only; iOS/APNs not wired; `getInitialMessage` and `onMessageOpenedApp` exist; no actions or badges); haptics; share; clipboard; theme (system bars only in Business); location (Client foreground only); reduce motion; a11y (labels exist, but `design-review/ACCESSIBILITY.md` states screen-reader, focus order, 200 % scaling and device checks were **not done**); secure storage (token store exists; no app-level lock); url_launcher (Business only, no shared helper, no `queries` entries).

### 2.4 Security and compliance findings (ordered by severity)

| # | Finding | Evidence | Severity |
|---|---|---|---|
| S1 | **Release builds are signed with the debug key** in all four apps (Gradle TODO). Not store-publishable and not update-safe. | `apps/*/android/app/build.gradle.kts` `release { signingConfig = debug }` | High before any store/device-farm distribution; owner keystore required (see §6) |
| S2 | **No `ios/` project exists in any app.** Every iOS statement in this plan is design-only until `flutter create --platforms=ios` plus Apple team, bundle ids, APNs key and signing exist (owner-gated). | `ls apps/*/ios` | High for the "Android and iOS" requirement |
| S3 | ~~Pro location permissions unused~~ **RETRACTED.** Pro uses device GPS: `job_map_screen.dart` `loadRouteFromDevice` calls `Geolocation().currentPoint()` from `kunde_maps_sdk` for the route origin. The audit grepped only `Geolocator`. The permissions are needed; removing them would break the route screen. Unverified: how the SDK requests permission at runtime, and whether FINE is needed (SDK source not available in the audit session). | `job_map_screen.dart:39` | None; follow-up: verify SDK permission flow |
| S4 | OIDC callback uses custom URL schemes (`zangar://callback`); another app can register the same scheme on Android. Native in-app sign-in (ADR-009) reduces use of this flow, but the browser flow remains. Verified App Links reduce the risk. | manifests | Medium |
| S5 | No crash/error reporting and no global error handler; production failures are invisible. | grep | Medium |
| S6 | No `FLAG_SECURE` / task-switcher privacy for sensitive screens (payments, documents). | grep | Low-Medium |
| S7 | Photos are uploaded at picker defaults: no downscale, EXIF (incl. GPS) not stripped by the app. Server-side stripping not verified. | `ImagePicker` calls | Medium (privacy) — verify server first |
| ok | `allowBackup=false`; refresh token in Keystore-backed store; interface forbids plain files; 401 refresh-once logic. | manifests, `zangar_identity` | — |

Not verified in this audit: network-security config / cleartext policy of DEV builds, ProGuard/R8 rules, dependency CVEs, backend EXIF handling, branch-protection settings (API returned 403 to the agent token).

## 3. Architecture proposals

- **Do not create empty packages.** Extract a shared package only when a second app needs the same code. Existing shared packages: `zangar_design`, `zangar_identity`, `zangar_phone_signin`, `zangar_push`.
- **First extraction candidate: `zangar_device`** (name tentative) holding thin, plugin-free-interface wrappers: `Haptics`, `Clipboard`, `ExternalLauncher` (tel/maps/https with allow-list), `ShareService`, `Connectivity`/reachability. Business logic depends on the Dart interface, plugins are adapters (matches "independence from concrete plugins"). Created in the PR that adds its first real use, not before.
- Later, only on demand: `zangar_security` (biometric lock, screen privacy), `zangar_media` (pick/compress/strip EXIF), `zangar_storage` (local DB), `zangar_background`, `zangar_deep_links`. `zangar_location` and `zangar_payments` wait for Stage 4 / 7 product scenarios.
- **Pigeon** is deferred until the first custom native API is needed (likely quick actions or Live Activities). Prefer well-maintained federated plugins first.
- Plugin selection checklist (per PR description): maintenance, Flutter 3.50.1 compatibility (CI pin), Android/iOS support, licence, advisories, permissions added, size, battery, alternatives. One plugin per task.
- Deep links: own `app_links`-style integration must route through the existing auth controller and return the user to the original protected action after sign-in; Client guest mode stays.
- Interactive notification actions must call backend endpoints that re-check RBAC, order state and idempotency; notification payloads are never trusted.
- Persisted offline queues must carry an idempotency key per mutation (Constitution 8).

## 4. Stages

Order inside a stage is simplest first. Each item is its own small PR (process in §7).

**Stage 0 — audit and docs (this PR).**

**Stage 1 — simple wins** (no backend, mostly no new plugin): haptics (shared helper, honours OS settings), shared share/copy/launch helpers + extend to company/specialist/order-tracking links (only public links, never order data), system settings deep-links for permissions/notifications, theme polish (system bars for all apps), device capabilities (camera/biometrics availability, no identifiers), network awareness (reachability to the real backend, banner + retry), calendar add, quick actions, in-app review, accessibility basics (TalkBack/VoiceOver audit, 200 % text, reduced motion, 48 dp targets).

**Stage 2 — convenience and security:** fix S1 first; OTP autofill verification on devices and iOS one-time-code; Android SMS User Consent/Retriever (no `READ_SMS`); biometric unlock as a local convenience gate in front of the existing session (server auth unchanged); `FLAG_SECURE`/privacy overlay on sensitive screens; Android App Links + iOS Universal Links with `assetlinks.json`/`apple-app-site-association` (needs a domain: owner); session/device management on existing Identity endpoints; local notifications scheduling and channel management UI; photo picker, compression and EXIF stripping; QR scan/generate; document scan.

**Stage 3 — stability and background:** crash reporting + performance monitoring (provider choice owner-gated), remote config/feature flags (reuse backend flags, Constitution 10), local DB and offline cache with idempotent retry queue, background sync/upload via WorkManager/BGTaskScheduler (best effort), in-app updates, edge-to-edge, predictive back, adaptive layouts, tablets and foldables.

**Stage 4 — order experience:** foreground → controlled background location for Pro during an active order only (stop on completion/cancel), ETA/route via ZANGAR Maps, geofencing, interactive notifications, time-limited server-signed QR tokens for arrival/completion/invites/promos.

**Stage 5 — OS integration:** Android widgets and Live Updates, iOS Live Activities/Dynamic Island, lock-screen widgets, Spotlight/AppSearch, App Intents/App Actions. No sensitive data on the lock screen without privacy settings.

**Stage 6 — communication/media** (only with product scenarios and backend contracts): voice messages, video, STT/TTS, OCR/receipts, contact picker, in-app calls/VoIP, number masking.

**Stage 7 — payments/wallets** (needs PSP/merchant/legal inputs per ADR 013, `docs/payments/PSP_SELECTION_KZ.md`): Apple/Google Pay, Wallet passes, loyalty cards, QR payment, NFC. No fake production payments; commission stays business-side.

**Stage 8 — advanced security:** Play Integrity, App Attest/DeviceCheck, risk-based auth, device trust, replay protection, admin-operation hardening, security and privacy audits. Root/jailbreak is a risk signal, not an automatic block.

**Stage 9 — backlog only (not now):** ARCore/ARKit, on-device ML, Wear OS/watchOS, voice assistants, Bluetooth.

## 5. Blockers and owner-gated items

| Item | Needed from owner |
|---|---|
| iOS in general (S2) | Apple Developer account, bundle ids, APNs key in the Firebase project, signing/provisioning, a macOS runner (CI is Linux) |
| Release signing (S1) | Android upload keystore in protected secrets, Play Console, app signing enrolment |
| App/Universal Links | Production domain and hosting for `assetlinks.json`/AASA |
| Crash reporting, remote config provider | Provider decision and any paid plan |
| Play Integrity / App Attest | Google Cloud project / Apple capabilities |
| Payments, wallets, VoIP, number masking | Merchant/PSP/provider contracts and legal review (Kazakhstan) |
| Real-device acceptance | Physical Android and iOS devices (DEVICE_VERIFIED) |

Per AGENTS.md, a blocked external integration is recorded and the next available task is taken.

## 6. First ten small tasks (sorted simple → complex)

| # | Task | Why now | Size | Notes |
|---|---|---|---|---|
| 1 | ~~Remove unused Pro location permissions~~ **Withdrawn (S3 was wrong).** Now: verify how `kunde_maps_sdk` requests location permission in Pro and record the data-safety entry | Pro needs GPS for routes | XS | Read SDK source; change the manifest only if FINE is provably unnecessary |
| 2 | Release signing from CI secrets for all four apps, debug fallback only for local runs (S1) | Security-critical, blocks store/updates | S | Owner supplies keystore/secrets; do not add secrets to Git |
| 3 | Shared haptics helper + apply to confirm order, success, error, favorite toggle | Reuses `HapticFeedback` (no plugin) | S | Respect OS setting; unit test the mapping |
| 4 | Shared copy-to-clipboard helper (order number, address, promo, public link); Android 13+ shows its own toast, so no duplicate on 13+ | Existing partial use | S | Never copy tokens |
| 5 | Shared `ExternalLauncher` (tel:, geo/maps, https allow-list) + Android `<queries>` | One tested path replaces ad-hoc calls | S | Business already uses `url_launcher`; add to others |
| 6 | Extend share (company, specialist, booking link, invite) via existing `share_plus` | Plugin already present | S | Public links only; needs backend public-link contract check |
| 7 | System bars/theme polish for Client, Pro, Control + settings-deep-link for notifications/permissions | Business already has the pattern | S | Needs `app_settings`-style plugin or `Intent` via tiny Kotlin channel — pick one |
| 8 | Network awareness: reachability against the real backend, offline banner, retry on restore | Today only per-screen retry | M | Not "Wi-Fi = online"; start in Client |
| 9 | Accessibility audit of the four apps on TalkBack, 200 % text, reduced motion, 48 dp targets, fix blockers | `ACCESSIBILITY.md` lists these as NOT done | M | Must not break owner references |
| 10 | Crash/error handler hooks (`FlutterError.onError`, `PlatformDispatcher.onError`) behind an interface with a no-op default | Prepares provider choice without paying | S | Provider = owner decision; no PII in reports |

Recommended first task: **#3** (first user-visible improvement, no plugin) while **#2** waits for the owner's keystore; #1 is now a small verification task.

Tasks needing the owner: #2 (keystore), #10 provider later, every iOS item (S2), links domain, payments.

## 7. Recommended PR sequence and process

1. This docs PR (no code).
2. PR-1 Pro location-permission verification (docs). PR-2 release signing. PR-3 haptics. PR-4 clipboard. PR-5 launcher. PR-6 share. PR-7 system bars/settings links. PR-8 network awareness. PR-9 accessibility fixes (one app per PR). PR-10 error hooks.
3. Then Stage 1 remainder (calendar, quick actions, review, capabilities), then Stage 2 in the order of §4.

Per feature (from the task brief, condensed): study existing code → check current Flutter/Android/iOS docs → minimal change → backend need → security/privacy → implement → tests → `flutter analyze` → `flutter test` → backend tests if touched → Android build → iOS build only where infrastructure exists → regression of existing flows → update docs and matrix → small PR → required CI green → fix review → squash-merge per AGENTS.md merge authorization → confirm main → record next step in `NEXT_TASK.md`. Screens touched also follow the design-conformance process in AGENTS.md.

## 8. Maintenance

The matrix is the source of truth for status. Update it only with evidence (test path, CI run id, capture path, device log). Revise this plan against the real state of the repository at the start of each stage.
