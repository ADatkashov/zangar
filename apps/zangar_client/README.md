# ZANGAR client app (apps/zangar_client)

Flutter consumer app. Implemented: sign-in ("Войти" -> existing branded Keycloak page in the system browser -> return -> session restored after restart -> refresh -> sign-out) and the **Home Services booking screens** from Stitch (services -> service card -> date/time/address -> review -> status). The booking screens talk to two interfaces implemented by `HttpBackend` (Home Services API on DEV, Bearer token from the shared SDK); when the service is unreachable the UI shows an honest error/"not connected" state and never sample data (see `docs/booking-contract-gap.md`). The DEV origin is `ZANGAR_HOME_SERVICES_URL` (default `https://zangar-dev-home-services.onrender.com`, valid only once the service is deployed). Design source and screen ids: `docs/design.md`. No Business/Pro/Control, payment, Account Security UI, passkey management or phone-loss recovery. Android only (iOS is not configured and is not claimed).

## How it is wired
| Piece | Choice |
|---|---|
| OIDC logic | `packages/zangar_identity` (path dependency). The app contains no PKCE/token code. |
| Issuer / client | `https://zangar-identity-dev.onrender.com/realms/zangar-dev` / `zangar-client` (public, no secret). Override: `--dart-define=ZANGAR_ISSUER=...` |
| Redirect | exactly `zangar://callback` (registered for `zangar-client` in `platform/identity/keycloak/realms/environments/dev.json`); manifest intent filter `scheme=zangar host=callback`. No wildcard. |
| Browser adapter | `flutter_web_auth_2` (Chrome Custom Tabs). It takes the authorization URL the SDK built, so the SDK keeps ownership of PKCE/state/nonce. No WebView. (`flutter_appauth` was not used: it builds its own request, which would bypass the SDK's `AuthBrowser` contract.) |
| Storage adapter | `flutter_secure_storage` (Android Keystore wrapped key, AES-GCM). `allowBackup=false` so ciphertext is not restored onto another device. |
| Cold start | `IdentityWarmUp` probes the OIDC discovery document before the browser opens; "waking up" text (ru/kk/en from the SDK) after 4 s, bounded budget (180 s), user can cancel. A sleeping Render Free instance is never allowed to turn one tap into several SMS: the browser (and the SMS request) only opens after Identity answers, and nothing retries automatically. |
| Single sign-in | `AuthController.signIn()` is single-flight; a second tap while one runs is ignored. |

Known limits: custom scheme `zangar://` can be claimed by another installed app (PKCE keeps a stolen code useless); PROD needs a verified Android App Link (see the SDK README). Once the system browser is open, "cancel" means closing it (Back); the app then shows "Вход отменён" with Retry/Back.

## Verification matrix (what was actually run, and where)
**1. Shared SDK (not repeated here):** `packages/zangar_identity` tests run in the `Identity` workflow, including a real-Keycloak integration test.

**2. App tests (`flutter test`, 21 tests, run locally and in CI `Client app`):** real SDK + fake browser + fake HTTP + in-memory store. They check the app's own behaviour and its calls into the SDK: authorization URL (client `zangar-client`, redirect `zangar://callback`, S256, scheme `zangar`), no `client_secret` in the token request, restore without network, cancel, provider error, double tap, sleeping Identity (waking text, cancel, bounded unavailable keeps the stored session), refresh success / network error keeps session / rejected token expires session, logout calls the SDK logout endpoint and clears the store, RU/KK/EN rendering, home screen shows no token. `KeystoreStore` is tested through a mocked platform channel: **the Keystore itself needs a device**.

**3. Android emulator against live DEV:** NOT RUN. This container has no `/dev/kvm`; the x86 emulator cannot run without hardware acceleration. Nothing was substituted with mocks and reported as an emulator result.

**4. Physical phone (Samsung): NOT RUN, needs a person.** Steps below.

**5. Server-side logout:** the SDK sends the revoke/logout request and ignores its result. The app tests prove the request is made and the local copy is wiped; they do NOT prove the Keycloak session ended. That is proven for the SDK against a real Keycloak in the `Identity` workflow, not on the phone.

## Samsung (physical phone) test, exact steps
1. Download the artifact `zangar-client-dev-apk` from the `Client app` workflow run of the merge commit (contains `app-release.apk` and `.sha256`). Verify: `sha256sum -c app-release.apk.sha256`.
2. Install: transfer the APK to the phone, open it, allow "Install unknown apps" for the file manager/browser when asked (or `adb install -r app-release.apk`). It is signed with the debug key, for DEV testing only.
3. Warm up DEV (optional, avoids a 60-100 s first wait): open `https://zangar-identity-dev.onrender.com/realms/zangar-dev/.well-known/openid-configuration` in the phone browser.
4. Open ZANGAR -> **Войти**. If Identity sleeps you see "Сервис просыпается…" with **Отменить**.
5. The branded page opens in Chrome Custom Tabs. Enter a test number and request the code once. DEV uses the **fake SMS provider**: no real SMS arrives. The code is readable only by someone holding DEV admin access: `GET https://zangar-identity-dev.onrender.com/realms/zangar-dev/zangar-test-sms/last?phone=<E.164>` with an admin bearer token and the edge secret header (as `platform/identity/tests/kc.py::sms_code` does). Enter it.
6. You return to the app: "Вы вошли". Tap **Обновить сессию**: "Сессия обновлена в HH:MM".
7. Swipe the app away (kill), open it again: still "Вы вошли" without any browser.
8. Cancel check: sign out, tap Войти, press Back in the browser: "Вход отменён", no SMS was requested by the app again; Retry/Back work.
9. Tap **Выйти**: sign-in screen; kill and reopen: still the sign-in screen.
Report which steps passed, the Android/One UI version and any screen that looked wrong.

## Build locally
`flutter pub get && flutter analyze && flutter test && flutter build apk --release --dart-define=ZANGAR_ENV=DEV` (Flutter 3.50.1, JDK 17, Android SDK 36). CI: `.github/workflows/client-app.yml`.
