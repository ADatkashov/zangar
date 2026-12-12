# ZANGAR Identity Platform (Keycloak)

Independent platform component (ADR-007). Own image, realm as code, database, Terraform state, pipeline (`.github/workflows/identity.yml`) and rollback. Business services depend only on the OIDC token contract (`contract/token-contract.md`).

```
keycloak/Dockerfile          pinned image + digest, kc build, start --optimized (never start-dev)
keycloak/realms/             realm.json, clients/*.json, environments/{local,dev}.json  (test/prod: add files when owner provides real domains)
sms-otp/                     Phone OTP Authenticator SPI (Java 21, Gradle): OtpService, SmsProvider contract, FakeSmsProvider, test endpoint
keycloak/themes/zangar/      login theme (functional phone/code forms, ru/kk/en messages; visual design is a later PR)
scripts/kc_realm.py          apply | check (drift, exit 2) | export | validate
scripts/local-up.sh          LOCAL stack: Keycloak + own PostgreSQL + apply realm
local/compose.yml            LOCAL only
tests/                       security + ops + resource-server integration tests, policy unit tests
monitoring/alerts.yml        alert rules: promtool-valid, every metric verified against live /metrics (NOT deployed: no monitoring stack)
```

## Local development
`platform/identity/scripts/local-up.sh` (needs Docker, Python 3.12). Generates throwaway secrets in `local/.env` (git-ignored). Issuer: `http://localhost:8180/realms/zangar-local`. Tests (from `platform/identity`): `set -a; . local/.env; set +a; cd tests; python -m unittest test_identity -v` (needs `pip install "PyJWT[crypto]==2.10.1"`); restart/backup tests: `IDENTITY_OPS_TESTS=1 python -m unittest test_ops -v`; resource server: start `templates/spring-service` with `OIDC_*` pointing at local and run `API_URL=... python -m unittest test_resource_server`.

## Test matrix (all run against real Keycloak 26.8.2 + PostgreSQL 17; expected behavior is in each test's docstring)
- `test_identity.py`: discovery/S256, four hardened clients, per-client token contract, missing/wrong PKCE, code replay (+revokes issued tokens), redirect URI look-alikes, implicit/direct grant refused, refresh rotation + **family revocation (hard assertion)**, concurrent refresh, logout, admin revoke, user disabled, role removed, brute force lockout, role gate for Business/Pro/Control, **MFA required for Control**, **SSO never bypasses Control MFA**, SSO between permitted apps, SSO not opening unpermitted apps, no self-registration / self role / tenant / verified-phone, E.164, key rotation with overlap, JWKS public-only, realm idempotency, drift detection, non-destructive apply.
- `test_phone_otp.py` (13): registration of an unknown number (one account, random username, verified phone), same number -> same account, **no takeover through an unverified number**, no SMS/account for unknown numbers in Business/Pro, indistinguishable screens for known/unknown numbers, 5-attempt budget, replay, expiry, resend cooldown + invalidation, per-phone SMS bombing limit, concurrent redemption (exactly one winner), malformed numbers, admin-only fake-SMS endpoint, no code/phone in logs or metrics.
- `sms-otp` unit tests (17): hashing (no plain code/phone/IP in the store), TTL, single use, brute force budget, parallel verification = exactly one success, parallel guessing <= budget, cooldown, per-phone and per-IP hourly limits, decoys, delivery failure, E.164 normalization, production guard.
- `test_ops.py`: Keycloak restart persistence (keys, users, sessions), PostgreSQL restart recovery, `pg_dump` → isolated restore with identical signing keys and users.
- `test_account_api.py`: user-scoped account REST (`zangar-account` SPI: own sessions list/end/revoke-others with step-up, passkey metadata) authenticated by the caller's own Bearer token; unauthenticated 401, another user's session 404, no secrets/PII in responses. Stock Account Console clients stay disabled (see `test_account_console.py`).
- `test_resource_server.py`: 401/403/200 on the Spring template with real tokens, ID token refused, tampered token, real expiry, Keycloak outage with warm JWKS cache.
- `templates/spring-service` `JwtValidationTest`: wrong signature/issuer/audience, expired, not-yet-valid, missing subject, `alg=none`, HS256 key confusion, `azp` restriction (real RSA signatures).
- `test_ops.py` also proves Keycloak REFUSES TO START with FakeSmsProvider outside local/dev/test, with an unset environment, with a fixed-code bypass or without the OTP pepper.
- `BackChannelLogout` (3): a real HTTP receiver gets Keycloak's signed logout token after admin session revoke and after RP logout; token validated per OIDC Back-Channel Logout 1.0 (RS256 via JWKS, iss, aud=client, iat, unique jti, events claim, sid/sub, no nonce). The four public mobile clients have no server endpoint: a receiver exists only for confidential/BFF clients (Control Web BFF, not built).
- `tests/e2e/screens.js`: Playwright on real flows, 9 screens, mobile/desktop x light/dark, ru/kk/en, axe (WCAG 2.1 AA serious/critical = 0); screenshots in `docs/screenshots/`. NOT implemented: passkey screen (no WebAuthn flow yet), recovery screen, account-security screen (account theme).
- NOT covered (needs missing components): real mobile browser/App Link flow, cross-tenant access and multi-organization membership (need a business service owning membership), real Keycloak-version upgrade/rollback.

## Runbooks
**DEV deployment** (after owner approves Apply, a paid Render plan and a registry): Terraform Plan/Apply `identity-dev` → publish image → set Render secrets (`KC_BOOTSTRAP_ADMIN_*`) → first start creates master admin → `kc_realm.py apply --env dev --url https://<identity-host>` with a dedicated admin → delete bootstrap admin → Smoke. Not executed: nothing is deployed.
**Change the realm**: edit `keycloak/realms/**`, PR (policy validation + integration tests run), then `kc_realm.py check` (drift) and `apply`. Console edits are drift; `check` exits 2. Back up first: `pg_dump -Fc` and `kc_realm.py export`.
**Add an application**: new `clients/<id>.json` + entries in each environment file + role in `realm.json` if the app has its own gate + extend `flow_spec`; the validator enforces public/PKCE/no wildcard. Never reuse a client id across mobile/web.
**Connect a backend**: use the template `SecurityConfig` (`OIDC_ISSUER`, `OIDC_AUDIENCE=zangar-api`, optional `OIDC_ALLOWED_CLIENTS`); map (`iss`,`sub`) to the internal user; enforce organization/resource access in the service; add cross-tenant negative tests.
**Service account**: when a service must call another: new confidential client with Client Credentials only, own audience, minimal roles, secret stored in the platform secret store; rotate by creating a second secret, deploying, then revoking the first.
**Users**: operators are provisioned by an identity admin (no public registration), must enroll TOTP at first sign-in; privileged roles are granted only through the admin API/console by an identity admin, audited by admin events. Control role ≠ Keycloak admin; Keycloak admins live in `master` with their own MFA.
**Rotate secrets / keys**: DB password via Terraform role + Render secret, then restart; admin credentials: reset in `master`; signing key: add a new `rsa-generated` provider with higher priority, keep the old one active/passive for ≥ JWKS cache TTL + 5 min, then remove it (tested by `test_key_rotation…`).
**Backup/restore**: `pg_dump -Fc --no-owner` of database `keycloak` contains realm, keys and credentials; restore into a fresh PostgreSQL and start the same image (verified by `test_ops`). Neon PITR window on Free is 6 h: schedule dumps to storage the owner approves. Before every Keycloak upgrade take a dump: schema migration makes image-only rollback unsafe.
**Incident**: (1) brute force/fraud: disable users or tighten `failureFactor`, revoke sessions via admin API; (2) key compromise: rotate key, remove old key immediately (accepts logging everyone out), revoke sessions; (3) outage: APIs with warm JWKS keep validating until tokens expire (≤5 min), new sign-ins fail; restore from last dump if the database is lost.
**Troubleshooting**: `--optimized` ignores build options set at runtime (this is why health-on-main-port is set in the Dockerfile builder stage); `invalid_redirect_uri` → client/env file mismatch; cookies marked Secure over http only in LOCAL tests.

## Sizing
See `docs/performance.md`: 2 GB is enough with headroom (peak RSS 874 MiB under saturating load), 512 MB is not. Health is served on the public port (`/health/ready` is DB-aware); `/metrics` stays on the unpublished management port.

## Honest limits
Single instance DEV design; PROD HA is architecture only. Monitoring rules exist but no stack. Metric/alert coverage for login failures needs extra Keycloak options (see `monitoring/alerts.yml`).

## Phone OTP (Phase I3)
Authenticator `zangar-phone-otp` in per-client browser flows: Client (self-registration allowed), Business/Pro (existing accounts only, role gate), Control keeps password + TOTP. State lives in Keycloak's SingleUseObjectProvider (cluster-shared, TTL = cleanup), never in a JVM map. Defaults (all configurable per flow): 6 digits, TTL 120 s, resend cooldown 60 s, 5 attempts, 5 SMS/phone/h, 20 SMS/IP/h. Only HMAC-SHA256 (secret pepper `ZANGAR_OTP_PEPPER`) of a salted code is stored. Runtime environment variables: `ZANGAR_ENV` (local|dev|test|prod; unset = prod), `ZANGAR_SMS_PROVIDER` (`fake` only), `ZANGAR_OTP_PEPPER` (secret, required outside local); `ZANGAR_OTP_FIXED_CODE` must never be set. Real SMS provider: implement `SmsProvider` (see `docs/sms-provider-contract.md`) after the owner picks a vendor; none is connected.
Known limits: SMS delivery adds latency for known numbers in no-registration flows (timing side channel, mitigated by identical responses only); safe phone CHANGE for logged-in users and passkeys are NOT implemented yet.

## DEV test numbers (no real SMS yet)
`ZANGAR_OTP_TEST_NUMBERS` (comma list of SYNTHETIC numbers `+7701999xxxx`, max 10) + `ZANGAR_OTP_TEST_CODE` (6 digits) give those numbers a constant code so a phone can sign in without reading the fake SMS from CI. Both must be set together, only when `ZANGAR_ENV` is `local`, `dev` or `test`; any other environment, a number outside the reserved range or a malformed code aborts Keycloak startup. Every other number keeps a random code, and cooldown, rate limits, expiry and the attempt limit apply to the test numbers too. The global `ZANGAR_OTP_FIXED_CODE` bypass stays forbidden in every environment. Setting these variables on the Render service and redeploying Identity DEV is a separate, owner-approved step; they must never be set on PROD.


## Native in-app phone sign-in (ADR-009, server side; OFF by default)
Two public endpoints in the same SPI jar (`NativeAuthResourceProviderFactory`): `POST /realms/{realm}/zangar-native-auth/otp/request` (client_id, redirect_uri, phone, code_challenge, state, nonce, scope -> `txn`, `code_length`, `expires_in`, `resend_after`) and `.../otp/verify` (txn, code -> a STANDARD authorization code + state/iss; the app exchanges it at the normal token endpoint with its `code_verifier`).
- **Same rules as the browser flow, not a copy:** `OtpService` (code lifetime, single use, attempts, cooldown, per-phone and per-IP send limits, decoy for unknown numbers), the limits are read from the client's own browser-flow `zangar-phone-otp` step (`FlowOtpConfig`), accounts through the shared `PhoneAccounts` (verified-phone match only, exactly one account per number, self-registration only where the flow allows it).
- **Gates, all answering 404:** `ZANGAR_NATIVE_OTP=1` (default off; set only in LOCAL compose) AND client attribute `zangar.native.otp=true` (declared only for `zangar-client`; the realm validator refuses it on any other client) AND a public code-flow client AND a phone-OTP step in its browser flow. Business, Pro and Control have none of it.
- **Fail closed:** a pending required action or consent -> `409 use_browser`, no code. Disabled account, unknown number without registration, or two accounts on one number -> the same `401 invalid` as a wrong code.
- **Transaction handle (`txn`)** binds phone, client, redirect URI, PKCE challenge, state and nonce; 256-bit random, stored only as a keyed hash, ends on success/expiry/attempt budget; wrong guesses keep it.
- No browser cookie is created or returned. Audit events (`native_otp_*`) carry only the keyed `phone_ref`; the LOGIN event is marked `zangar_native=otp`.
- Tests: `NativeTransactionsTest` (unit), `test_native_otp.py` (real Keycloak: full flow, claims equal to the browser flow, attempts, expiry, cooldown, limits, binding, PKCE, other clients, disabled user, `use_browser`, refresh rotation, logout, audit). NOT done yet: the Dart SDK and the two screens, DEV rollout, Samsung check.
