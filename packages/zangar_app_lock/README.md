# zangar_app_lock

Local biometric unlock (fingerprint / Face ID) of an already stored ZANGAR session, shared by Client, Business, Pro and Control.
It is independent of passkeys: nothing is registered on the server, Keycloak is not involved, and no biometric data reaches the app.

## Wiring (see any app's `main.dart` and `app.dart`)

1. `final lock = AppLock(session: session, store: store); await lock.start();` before `runApp`.
2. `await lock.whenUnlocked();` before the app restores or uses the session.
3. `AppLockGate` in `MaterialApp.builder` covers the whole app; `maybeOfferAppLock` offers the lock after sign-in (before the passkey offer).
4. `AppLockSetting` in Profile -> Security turns it on and off.

## Behaviour

- Offered once per account after SMS or passkey sign-in; "Not now" is remembered. Turning it on and off both need a biometric check.
- Asked on every cold start and after 2 minutes in the background. Only biometrics, no device PIN fallback.
- "Sign in another way" signs out on this device; the next sign-in goes through Keycloak with its usual factors (Control keeps MFA).
- Logout, a refused refresh token or another account's session remove the lock record. An offline start keeps the session and still asks.
- A changed set of enrolled biometrics (Android: invalidated Keystore key; iOS: `evaluatedPolicyDomainState`) offers only a new full sign-in.

## Limits

- It is an application-level gate. Tokens stay where `SecureStore` keeps them (Keystore / Keychain) and are not cryptographically bound to
  the biometric check, so it does not protect against a rooted or jailbroken device.
- Android 9 (API 28) or newer and iOS; elsewhere (and on Control web) the setting and the offer are not shown.
- On Android only enrolment of strong (class 3) biometrics invalidates the marker.
- The system "recent apps" thumbnail is not hidden.
