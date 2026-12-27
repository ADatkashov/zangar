# zangar_identity

Shared identity core for the four ZANGAR Flutter apps (ZANGAR, Business, Pro, Control). Pure Dart, so it is unit-testable without a device; apps plug in two small adapters.

## What is implemented and verified
- OIDC Authorization Code + PKCE (S256), `state` and `nonce` validation, issuer/audience check of the ID token, public client (the config has no secret field).
- One OIDC client per app (`IdentityApp`): `zangar-client`, `zangar-business`, `zangar-pro`, `zangar-control`; redirect `<scheme>://callback`; wildcard redirects and non-https issuers (outside localhost) are refused.
- **Single-flight refresh**: any number of concurrent callers share one refresh request (with refresh-token rotation and reuse detection, parallel refreshes would revoke the whole token family). New refresh token is persisted before use.
- 401 handling: one refresh + one retry, then the session is expired; 403 handling: no refresh, no sign-out, `IdentityEvent.forbidden`; network/5xx on refresh keeps the session.
- Session restore (no network), logout (server-side revoke, local wipe even if offline), `AuthState` stream.
- Tests: 18 unit tests (mocked IdP) and a real-Keycloak test (`test/keycloak_integration_test.dart`): real login through the phone-OTP screens and 25 concurrent refreshes that produce exactly one token request while the token family stays valid. CI runs both (`Identity` workflow).

## Native phone sign-in (ADR-009, consumer app only)
`IdentitySession.requestPhoneCode(phone)` and `verifyPhoneCode(challenge, code)` talk to the realm's `zangar-native-auth` endpoints. The server keeps every rule (one-time code check, expiry, attempt and resend limits). A right code returns a STANDARD PKCE-bound authorization code, exchanged at the normal token endpoint with the same state/nonce/ID-token checks as the browser flow, so refresh rotation and logout are unchanged. No browser is opened and nothing secret is in the app. Available to the four ZANGAR apps; the server decides per client (feature attribute, role gate `zangar.required.role`, control only in the DEV-only exception), so a client without the attribute answers 404 and the app falls back to the browser. `NativeSignInException.needsBrowser` tells the app to use the browser flow (feature not enabled on the server, or the account has a pending step). Tests: `test/native_phone_test.dart` (mocked server) and `test/native_keycloak_integration_test.dart` (real local Keycloak with `ZANGAR_NATIVE_OTP=1`).

## Passkeys
`loginWithPasskey()` signs in with a passkey alone; `addPasskey()`, `listPasskeys()` and `deletePasskey(id)` manage them; `shouldOfferPasskey()`/`markPasskeyOffered()` decide the one-time offer. The WebAuthn ceremony is Keycloak's own page in the system browser, so the operating system asks for the fingerprint, face or screen lock and no biometric or key reaches the app. Registration carries a recent sign-in into the browser with a one-time ticket (`zangar-passkeys` endpoints, see `platform/identity/README.md`), so no second SMS is needed; the app keeps its own session and ends the browser one. A handoff can only register a passkey (its tokens carry no roles). `deletePasskey(id)` needs a sign-in at most five minutes old: after an older one it asks for the passkey or an SMS code in the browser and returns `false` if the user closes it. Client, Business and Pro only; Control's flow is unchanged. Tests: `test/passkeys_test.dart` here and `platform/identity/tests/e2e/passkey_app.js` against a real Keycloak.

## What is NOT implemented (and therefore not claimed)
- The Flutter adapters. `AuthBrowser` must be implemented with `flutter_appauth` (or `flutter_web_auth_2`) using the system browser; `SecureStore` with `flutter_secure_storage` (Keystore/Keychain). Never SharedPreferences, never an embedded WebView.
- Android App Links / iOS Universal Links (required for PROD redirects; DEV uses custom schemes), deep-link wiring per platform.
- Refresh coordination across isolates/processes (a background isolate refreshing concurrently with the UI isolate); account switching; step-up authentication.
- No passkey check on a physical Android/iOS device yet.

## Integration plan
1. Foundation PR creates `apps/<app>` and depends on `packages/zangar_identity` (path dependency).
2. Per app: `IdentityConfig.forApp(IdentityApp.x, issuer: <env issuer>)`, `FlutterAppAuthBrowser`, `KeychainStore`.
3. HTTP layer: all backend calls go through `IdentitySession.send(...)`; react to `events` (`sessionExpired` -> sign-in screen, `forbidden` -> "no access" screen).
4. Android/iOS E2E against DEV once DEV exists; verify App Links for PROD before enabling https redirects.
