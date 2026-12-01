# ADR-007: Independent Identity Platform (Keycloak)

Status: Accepted (owner-directed 2026-12-01). Supersedes the "provisional / spike" parts of ADR-006; ADR-006 stays the provider-selection record and the ZITADEL fallback. Implementation status is tracked in NEXT_TASK.md, never here.

## Decision
Keycloak is deployed as an **independent platform component** of the monorepo: `platform/identity/` (image, realm as code, tests, runbooks), its own Neon project, its own Render service, its own Terraform state (`zangar-identity-<env>`), its own workflow (`identity.yml`) and its own version/rollback. It is not embedded in, deployed with, or databased with any business service. One person has one global ZANGAR account.

Why Keycloak (ADR-006 criteria, now evidence-based): Authorization Code + PKCE S256, refresh rotation with reuse detection (family revoked), admin session revoke, per-client flows (role gate, mandatory MFA), user profile with admin-only attributes, key rotation with overlap, partial export and a DB that fully contains realm, keys and credentials were all exercised against Keycloak 26.8.2 (see tests listed in `platform/identity/README.md`). Not chosen: a self-written authorization server (security liability), hosted CIAM (per-MAU cost, lock-in).

## Responsibility split
Keycloak: identity, credentials, passwordless/MFA/passkeys, sessions, tokens, SSO, account security, **platform roles** (`consumer`, `business`, `pro`, `control`).
Business services: profiles, organizations, membership, business roles, permissions, tenant isolation, resource ownership, business audit. Link = `issuer + sub` → internal user id. Phone/email/username are never identifiers. No `org_id` claim, no per-organization role or realm; tenancy is **not** a Keycloak attribute (the user profile does not declare it, so it cannot even be stored). Keycloak Organizations stay disabled (`organizationsEnabled=false`): membership has N:M, scoped permissions and audit needs that belong to the business contour (Constitution 2, 7); revisit only for enterprise federation (SSO per customer company).

## Realm and clients
One user realm per environment (`zangar-local|dev|test|prod`); `master` is for Keycloak administration only. Four public OIDC clients (`zangar-client|business|pro|control`): code flow only, PKCE S256, system browser, no secret, no direct/implicit grants, `fullScopeAllowed=false`, per-client role scope mapping (token carries only that app's roles), per-client audience (`zangar-api`; Control also `zangar-control-api`), explicit redirect/logout URIs (no wildcards; prod/test must be verified https App/Universal Links, enforced by the validator). A Control Web BFF would be a separate confidential client `zangar-control-web` (HttpOnly cookie session) created when that BFF exists; mobile and web clients never share one client id. Service accounts: one confidential client per calling service with Client Credentials, minimal roles, own audience, rotated secret; none exist yet because no service calls another service.

## Access and sessions (per client; ceiling = realm 30 d idle / 90 d max)
| Client | SSO idle / max | Rationale |
|---|---|---|
| zangar-client | 30 d / 90 d | consumers expect to stay signed in; refresh rotation limits stolen-token value |
| zangar-pro | 14 d / 60 d | worker app, shared devices possible |
| zangar-business | 7 d / 30 d | handles money/staff data |
| zangar-control | 30 min / 8 h | privileged; **no SSO** (flow has no cookie step), password+TOTP every sign-in |
Access token 5 min; refresh rotation, `refreshTokenMaxReuse=0`; brute force protection on. Business/Pro use SSO but the role gate runs *after* the cookie step, so a session from another app never opens an app the user lacks.

## Token contract and revocation (documented, tested)
Resource servers must verify signature (RS256 only), issuer, audience, exp/nbf, non-blank subject and, where required, `azp`. ID tokens are refused by APIs. JWKS has `Cache-Control: no-cache`; caching is the resource server's duty (Nimbus cache + refetch on unknown `kid`); key rotation must keep the old key published for ≥ cache TTL + one access-token lifetime. **Logout, admin session revoke, disabling a user and removing a role take effect on the next refresh; an already issued access token stays valid until it expires (≤ 5 min).** No instant JWT revocation is claimed. Back-channel logout to relying parties is NOT implemented/verified: RP logout and admin revoke are different from OIDC Back-Channel Logout delivery (open item, needs a receiving service).

## Phone OTP strategy (NOT implemented yet)
Keycloak has no built-in SMS OTP. Target: custom Authenticator SPI (Java, packaged into `platform/identity/keycloak/providers`) with an `SmsProvider` abstraction, `FakeSmsProvider` that is impossible to load outside local/dev/test (startup refusal in prod), E.164 normalization, unique verified numbers, hashed one-time codes with expiry/attempt/cooldown/rate limits, anti-enumeration responses, SIM-swap cooldown for sensitive changes. A real SMS provider is a paid external contract and needs owner approval. Until then phone login is only specified; the realm already holds `phone_number` (E.164-validated, admin-only edit) and `phone_number_verified`.

## Infrastructure isolation and operations
Own Neon project (physical DB isolation from every business database; role = DB owner; direct, non-pooled endpoint because Keycloak migrates schema and holds long transactions), own Render service (Keycloak does not fit a 512 MB tier: measured ~580 MiB RSS idle on JVM), own state. Image: pinned tag + digest, `kc.sh build` then `start --optimized`, JSON logs, health/metrics on an unpublished management port. Bootstrap admin is a one-time secret, not in Terraform state, to be replaced by a scoped admin service account. Realm changes: `kc_realm.py apply/check` — idempotent (0 writes when in sync), non-destructive (extras are reported as drift and removed only with `--allow-destructive`), never deletes realms/users. Backup: `pg_dump` contains realm, keys and credentials (restore into an isolated stack verified); config-only export via `kc_realm.py export`. Rollback: container rollback is safe only within the same Keycloak schema version; after an upgrade that migrated the schema, rollback = restore the pre-upgrade dump (take it before every upgrade).
PROD: ≥2 instances behind a load balancer, shared PostgreSQL, Keycloak distributed cache (JDBC_PING default), rolling update only within a patch release; multi-region is a separate decision. No Kubernetes/Redis/Kafka for Identity.

## ZITADEL fallback criteria
Switch (new ADR) if any: phone OTP SPI cannot reach the security bar or maintenance cost exceeds an alternative; a Keycloak CVE class with no timely fix; Render cost for HA Keycloak exceeds budget with ZITADEL materially cheaper. Services keep depending only on OIDC (issuer + JWKS + `roles`), so the switch changes no service code.
