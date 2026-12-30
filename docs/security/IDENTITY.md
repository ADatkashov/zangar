# Identity and sessions

From `platform/identity`, `packages/zangar_identity` and the Control BFF (2026-12-29). **[I]** implemented in code,
**[N]** not implemented, **[U]** unverified on a deployment. Details: `platform/identity/README.md`,
`platform/identity/contract/token-contract.md`, ADR-007, ADR-009.

## Sign-in

| Who | Method |
|---|---|
| Client, Business, Pro | Phone one-time code (6 digits), in-app (ADR-009, gated by server settings) or system browser; optional passkeys **[I]** |
| Control | Password and second factor (TOTP or recovery code) **[I]**. A DEV-only SMS exception exists; on DEV operators use a single factor (see audit). MFA for PROD operators must be enforced **[U]** |

- Authorization Code with PKCE S256, public clients, no implicit or password grant **[I]**.
- Self-registration only for Client, plus an isolated DEV-only Business enrolment flow **[I]**.
- Real SMS providers are coded but not connected; DEV uses a fake provider and reserved synthetic numbers **[U]**.

## One-time codes **[I]**

Code lifetime 120 s, single use, 5 attempts, 60 s resend cooldown, at most 5 SMS per phone per hour, per-IP hourly limit;
only a keyed hash of the code is stored; events carry no phone number or code. A bounded, time-limited DEV elevation
exists for synthetic numbers. Residual hardening items are in the audit.

## Tokens and sessions

| Item | Value in the realm file |
|---|---|
| Access token | 300 s, RS256 |
| Refresh token | rotated; reuse revoked |
| Consumer sessions | idle 30 days, maximum 90 days |
| Control sessions | idle 30 min, maximum 8 h |
| Brute-force protection | temporary lockout, threshold 5 |
| Identity events | kept 90 days; admin event details off |

Live realm drift from these files is checked by `kc_realm.py check` **[U]**.

- Apps store the session in Android Keystore or iOS Keychain; refresh is single-flight; a late refresh cannot restore a
  signed-out session **[I]**.
- Control Web: `__Host-` cookie (Secure, HttpOnly, SameSite=Lax), 30 min idle that background reloads do not extend,
  ending the web session also ends the identity session (best effort) **[I]**.
- Users of Home Services can list and end their own sessions (`/api/v1/me/security/sessions`) and credentials **[I]**;
  needs the identity admin client, otherwise 503.
- Ending another person's session is done only by an identity administrator in Keycloak. An operator screen for it **[N]**.

## Account changes **[I]**

Phone change requires a code on the new number, notifies the old one and ends other sessions. Removing a passkey needs a
sign-in at most 5 minutes old. The Keycloak Account Console is disabled.

## Administration

- `/admin` and the master realm answer only with an edge secret header **[I]**; verification on the deployed origin **[U]**.
- Admin credentials used by automation and services are broader than needed; least-privilege accounts are required before
  PROD **[N]** (see audit).
- The Keycloak database runtime role is unprivileged **[I]**.

## Secrets and keys

`ZANGAR_OTP_PEPPER`, client secrets, database passwords and the edge secret live in the hosting secret store, never in
Git **[I]**. Signing-key rotation with overlap is tested locally **[I]**; a rotation schedule **[N]**.
