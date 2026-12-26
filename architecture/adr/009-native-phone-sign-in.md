# ADR-009: Native phone sign-in for the ZANGAR consumer app

Status: Accepted by the owner on 2026-12-05 (chat: "Принимаю ADR-009, начинай шаг 2") after the spike evidence (10/10 tests, see below). This amends ADR-007 for `zangar-client` only. Implementation is incremental: nothing is deployed, the feature flag stays off and DEV and the current browser sign-in are unchanged until the owner approves each rollout step.
Date: 2026-12-04

## Context
The consumer app (`zangar-client`) signs in through Keycloak's themed pages in a Custom Tab (Authorization Code + PKCE, `zangar://callback`). The owner wants both screens (phone, SMS code) inside the app, with no browser, Custom Tab or WebView.

Verified facts (repository and DEV discovery document, 2026-12-04):
- Keycloak 26.8.2 has no native/first-party sign-in API: the DEV discovery document lists no `authorization_challenge_endpoint` (the IETF draft "OAuth 2.0 for First-Party Apps" is not an RFC and is not implemented).
- `zangar-client` is a public, code-flow-only client (`directAccessGrantsEnabled=false`, validator-enforced); ROPC is deprecated and is refused by `kc_realm.py`.
- All one-time-code rules already live on the server in `OtpService` / `OtpConfig` (6 digits, TTL 120 s, single use by atomic take, 5 attempts, 60 s resend cooldown, 5 SMS/phone/h, 20 SMS/IP/h, HMAC with a secret pepper, uniform answers for unknown numbers).
- The Dart SDK (`zangar_identity`) already owns PKCE, state/nonce, ID-token checks, single-flight refresh with rotation, logout/revoke and Keystore storage. Its only browser dependency is `IdentitySession.login()` -> `AuthBrowser.authorize()`.

## Decision
Add a **server-side native sign-in scenario to the existing Identity SPI jar** for `zangar-client` only, and a matching native login in the SDK. The app never learns tokens from the OTP step: it receives a standard authorization code.

1. `POST /realms/{realm}/zangar-native-auth/otp/request` { phone, code_challenge } -> { txn, code_length, resend_after, expires_in }. Calls the same `OtpService.issue()` (same limits, same decoy for unknown numbers). `txn` is an opaque, single-use, server-stored handle that binds phone, client, PKCE challenge and expiry.
2. `POST .../otp/verify` { txn, code } -> { code, state } or a machine-readable error (`invalid`, `expired`, `too_many_attempts`, `cooldown`, `rate_limited`, `use_browser`). Calls the same `OtpService.verify()`; resolves/creates the user with the same rules as `PhoneOtpAuthenticator`; mints a **standard Keycloak authorization code** (bound to the PKCE challenge, client, redirect URI, nonce) through the same `AuthenticationManager` path the browser flow ends in.
3. The app exchanges the code at the **standard token endpoint** with its `code_verifier`. Therefore token contract, roles, audiences, refresh rotation + reuse detection, logout and events stay those of the browser flow.
4. The endpoints answer 404 unless the client carries the attribute `zangar.native.otp=true` (set by `kc_realm.py` for `zangar-client` only) and the env flag `ZANGAR_NATIVE_OTP=1` is set (default off). Business, Pro and Control keep their flows untouched.
5. **Fail closed:** if the user has any pending required action, consent, or the flow would need another step, the endpoint issues no code and answers `use_browser`. A future second step (recovery codes, SIM-swap cooldown, passkey enrolment) can therefore never be skipped silently.
6. No browser cookie is created or returned: the endpoint does not use `redirectAfterSuccessfulFlow` (which writes `KEYCLOAK_SESSION`/`KEYCLOAK_IDENTITY`); it attaches the user session and calls the OIDC protocol's `authenticated()` directly. (First spike run: the cookie WAS returned when `nextActionAfterAuthentication` was used, and a response filter did not remove it; hence this construction.) The browser flow stays available as a fallback and for passkeys.
7. No secret in the APK: the client stays public, `code_verifier` never leaves the device.

SDK/app: `NativePhoneSignIn` in `zangar_identity` (request, verify, code exchange on the existing `_post`/`_accept`/nonce check), refused for every `IdentityApp` except `client`; two screens and two `AuthController` phases in `zangar_client`. `flutter_web_auth_2` is removed from the client only after the Samsung check.

## Spike (this PR)
A throwaway provider (`platform/identity/spikes/native-code`, test image only, never in the production jar or image) skips the phone proof and answers one question: can a custom endpoint mint a standard authorization code without a browser, with the same token result as the browser flow? `identity-native-spike.yml` runs real-token tests: code issued, no cookies, nonce in the ID token, claims equal to the browser flow, PKCE binding, single use, refresh rotation and reuse detection, logout revocation, other clients and bad redirect/challenge refused, endpoint not public, disabled user refused, pending required action -> `use_browser`, LOGIN event written.

Result (CI, real Keycloak 26.8.2, head f02ff94): 10/10 tests green; see NEXT_TASK.md (session 9, part 8). The first run found a browser cookie leak, fixed by construction (item 6).

Gate: if the spike cannot be made green without unsafe workarounds, this ADR is withdrawn and the app stays on the browser flow (optionally with Custom Tabs).

## Consequences and risks
- Uses Keycloak internal (unsupported) classes: pinned to 26.8.2 and covered by real-Keycloak tests on every Keycloak bump; the fallback is the browser flow.
- Any new sign-in step in the consumer flow must be mirrored or must make the endpoint answer `use_browser` (item 5).
- Passkey sign-in is not part of the native screens (needs native WebAuthn); it stays in the browser flow.
- SMS pumping: limits per phone and IP exist, but there is no attestation (Play Integrity) or captcha. Required before a paid SMS provider is connected.
- ADR-007 text "system browser" for the four clients changes for `zangar-client` only once this ADR is accepted: the client keeps code flow + PKCE and no direct grant, but its first-party UI may collect the phone number and the SMS code.

## Rollout (each step needs the owner's separate permission where it touches DEV)
1. ADR + spike (this PR). 2. Server scenario behind `ZANGAR_NATIVE_OTP` (default off) with unit and real-Keycloak tests; Identity Image. 3. SDK + screens. 4. DEV: deploy the Identity image, set the flag, build the APK, check on the Samsung (no browser launched; wrong code x5 blocked; resend cooldown; restart keeps the session; refresh; logout; booking scenario).

## Amendment 2026-12-06 (owner request: in-app sign-in for Business, Pro and Control like the Client app)
- Scope widened from `zangar-client` only to `zangar-business` and `zangar-pro`, and to `zangar-control` **only** under the DEV-only SMS exception of the ADR-007 amendment. Control with password + TOTP (every other environment) keeps its browser flow; `kc_realm.validate` refuses `zangar.native.otp` on control unless `controlDevSmsException` is declared in the `dev` environment.
- The native path skips the browser flow's role gate, so it gets its own: a client attribute `zangar.required.role` (declared in `clients/*.json`, mandatory for every non-consumer native client, validator-enforced). `verify` answers `401 invalid` (same as a wrong code, no account oracle) when the resolved account lacks that role. Self-registration stays as the client's browser flow declares it: off for business, pro and control, so an unknown number never creates an account.
- Everything else in this ADR (single-use transactions, PKCE-bound standard code, no cookie, `use_browser` fail-closed, limits read from the client's own flow) applies unchanged.
- Tests: `test_policy` (scope and gate attribute), `test_native_otp::test_14` (holder gets a token with the role, account without the role is refused, unknown number creates nothing).

## Amendment 2026-12-10 (Business company enrollment, DEV)

DEV enables `zangar.business.enrollment` only on the existing public `zangar-business` client. The new browser flow alias keeps the previous gated flow available for other environments and rollout reversal. Both flows continue to use the existing phone proof, subject resolution and PKCE binding. The browser flow also retains the WebAuthn alternative. The native endpoint permits the applicant token only when both the Business client attribute and the bound flow's registration policy are enabled. The stock realm registration endpoint stays disabled.

A verified applicant's access token has the ordinary Business client `azp` and API audience. It receives no new Keycloak role. Home Services derives its local applicant authority from the validated client claim and grants its existing partner authority to an applicant only when the onboarding record and tenant membership agree on activation. Existing Business role holders still use the established membership checks. Control retains its mandatory audience and role checks. Approval and creation of the tenant membership share one PostgreSQL transaction. No new API calls the Keycloak admin plane to grant roles.

Apply the Home Services migration and runtime grants, deploy its verified image, then ship the Identity image and apply the DEV realm. Before enabling other environments, configure approved legal documents and real SMS, and review the existing launch blockers.

## Amendment 2026-12-26: passkeys next to native phone sign-in
The native sign-in creates no browser session, so a passkey could not be registered after it. Decision: the WebAuthn ceremony stays on Keycloak's own pages in the system browser; the app carries its fresh sign-in there with a one-time ticket (60 s, single use, bound to user, client, session and PKCE challenge; authentication at most 300 s old), and passkey sign-in is requested with `zangar_passkey=1`. Native platform passkey APIs (Credential Manager / AuthenticationServices) were not chosen: they need a stable production domain with asset links and an Apple team, and a second server-side WebAuthn path. Revisit when those exist. Control is excluded. Security review follow-up (same date): the handoff session is powerless (no roles or API audience, never reused for SSO), and removing a passkey needs a server-verified sign-in at most 300 s old. Details: `platform/identity/README.md`.
