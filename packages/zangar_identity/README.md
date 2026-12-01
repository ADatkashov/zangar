# zangar_identity

Shared identity core for the four ZANGAR Flutter apps (ZANGAR, Business, Pro, Control). Pure Dart, so it is unit-testable without a device; apps plug in two small adapters.

## What is implemented and verified
- OIDC Authorization Code + PKCE (S256), `state` and `nonce` validation, issuer/audience check of the ID token, public client (the config has no secret field).
- One OIDC client per app (`IdentityApp`): `zangar-client`, `zangar-business`, `zangar-pro`, `zangar-control`; redirect `<scheme>://callback`; wildcard redirects and non-https issuers (outside localhost) are refused.
- **Single-flight refresh**: any number of concurrent callers share one refresh request (with refresh-token rotation and reuse detection, parallel refreshes would revoke the whole token family). New refresh token is persisted before use.
- 401 handling: one refresh + one retry, then the session is expired; 403 handling: no refresh, no sign-out, `IdentityEvent.forbidden`; network/5xx on refresh keeps the session.
- Session restore (no network), logout (server-side revoke, local wipe even if offline), `AuthState` stream.
- Tests: 18 unit tests (mocked IdP) and a real-Keycloak test (`test/keycloak_integration_test.dart`): real login through the phone-OTP screens and 25 concurrent refreshes that produce exactly one token request while the token family stays valid. CI runs both (`Identity` workflow).

## What is NOT implemented (and therefore not claimed)
- The Flutter adapters. `AuthBrowser` must be implemented with `flutter_appauth` (or `flutter_web_auth_2`) using the system browser; `SecureStore` with `flutter_secure_storage` (Keystore/Keychain). Never SharedPreferences, never an embedded WebView.
- Android App Links / iOS Universal Links (required for PROD redirects; DEV uses custom schemes), deep-link wiring per platform.
- Refresh coordination across isolates/processes (a background isolate refreshing concurrently with the UI isolate); account switching; step-up authentication; passkeys.
- No app uses it yet: the Flutter foundation (`apps/`) does not exist, so mobile integration is NOT done and no Android/iOS E2E ran.

## Integration plan
1. Foundation PR creates `apps/<app>` and depends on `packages/zangar_identity` (path dependency).
2. Per app: `IdentityConfig.forApp(IdentityApp.x, issuer: <env issuer>)`, `FlutterAppAuthBrowser`, `KeychainStore`.
3. HTTP layer: all backend calls go through `IdentitySession.send(...)`; react to `events` (`sessionExpired` -> sign-in screen, `forbidden` -> "no access" screen).
4. Android/iOS E2E against DEV once DEV exists; verify App Links for PROD before enabling https redirects.
