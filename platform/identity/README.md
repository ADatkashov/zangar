# ZANGAR Identity Platform (Keycloak)

Independent platform component (ADR-007). Own image, realm as code, database, Terraform state, pipeline (`.github/workflows/identity.yml`) and rollback. Business services depend only on the OIDC token contract (`contract/token-contract.md`).

```
keycloak/Dockerfile          pinned image + digest, kc build, start --optimized (never start-dev)
keycloak/realms/             realm.json, clients/*.json, environments/{local,dev}.json  (test/prod: add files when owner provides real domains)
keycloak/providers/          custom SPI jars (phone OTP, NOT implemented yet)
scripts/kc_realm.py          apply | check (drift, exit 2) | export | validate
scripts/local-up.sh          LOCAL stack: Keycloak + own PostgreSQL + apply realm
local/compose.yml            LOCAL only
tests/                       security + ops + resource-server integration tests, policy unit tests
monitoring/alerts.yml        alert rules (not deployed)
```

## Local development
`platform/identity/scripts/local-up.sh` (needs Docker, Python 3.12). Generates throwaway secrets in `local/.env` (git-ignored). Issuer: `http://localhost:8180/realms/zangar-local`. Tests (from `platform/identity`): `set -a; . local/.env; set +a; cd tests; python -m unittest test_identity -v` (needs `pip install "PyJWT[crypto]==2.10.1"`); restart/backup tests: `IDENTITY_OPS_TESTS=1 python -m unittest test_ops -v`; resource server: start `templates/spring-service` with `OIDC_*` pointing at local and run `API_URL=... python -m unittest test_resource_server`.

## Test matrix (all run against real Keycloak 26.8.2 + PostgreSQL 17; expected behavior is in each test's docstring)
- `test_identity.py`: discovery/S256, four hardened clients, per-client token contract, missing/wrong PKCE, code replay (+revokes issued tokens), redirect URI look-alikes, implicit/direct grant refused, refresh rotation + **family revocation (hard assertion)**, concurrent refresh, logout, admin revoke, user disabled, role removed, brute force lockout, role gate for Business/Pro/Control, **MFA required for Control**, **SSO never bypasses Control MFA**, SSO between permitted apps, SSO not opening unpermitted apps, no self-registration / self role / tenant / verified-phone, E.164, key rotation with overlap, JWKS public-only, realm idempotency, drift detection, non-destructive apply.
- `test_ops.py`: Keycloak restart persistence (keys, users, sessions), PostgreSQL restart recovery, `pg_dump` → isolated restore with identical signing keys and users.
- `test_resource_server.py`: 401/403/200 on the Spring template with real tokens, ID token refused, tampered token, real expiry, Keycloak outage with warm JWKS cache.
- `templates/spring-service` `JwtValidationTest`: wrong signature/issuer/audience, expired, not-yet-valid, missing subject, `alg=none`, HS256 key confusion, `azp` restriction (real RSA signatures).
- NOT covered (needs missing components): phone OTP tests, OIDC back-channel logout delivery, real mobile browser/App Link flow, cross-tenant access and multi-organization membership (need a business service owning membership), real Keycloak-version upgrade/rollback.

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
**Troubleshooting**: `--optimized` ignoring a build option (e.g. health on the main port) → option must be in the Dockerfile builder stage; `invalid_redirect_uri` → client/env file mismatch; cookies marked Secure over http only in LOCAL tests.

## Honest limits
Single instance DEV design; PROD HA is architecture only. Monitoring rules exist but no stack. Metric/alert coverage for login failures needs extra Keycloak options (see `monitoring/alerts.yml`).
