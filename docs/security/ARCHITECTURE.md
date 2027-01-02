# Security & Trust architecture

From the code on this checkout (2026-12-30). No deployed environment was tested. This is not a compliance or
production-readiness statement. Markers: **[I]** implemented in code, **[N]** not implemented, **[U]** unverified.

This file says where each security function lives. It does not repeat:

| Topic | File |
|---|---|
| Trust boundaries, actors, threats | `THREAT_MODEL.md` |
| Sign-in, tokens, sessions | `IDENTITY.md` |
| Roles and permissions | `AUTHORIZATION_MATRIX.md` |
| Personal data and retention | `DATA_PRIVACY.md` |
| Open findings | `SECURITY_AUDIT.md` |

## Shape

There is no separate security or trust service **[N]**. Each service enforces its own access rules and owns its data.
The only shared authority is Identity (Keycloak), which issues tokens that services validate locally.

```
Apps -> Identity (sign-in, tokens)
Apps -> Home Services / Beauty / Feature Flags (JWT checked in each service)
Control browser -> Control Web BFF -> services
Home Services: trust module -> security_event, incidents, risk rules, fraud cases
```

## Where functions live

| Function | Location | State |
|---|---|---|
| Token validation, route and role rules | `security/` package of each service | **[I]** |
| Operator permissions and operator audit log | Home Services and Beauty, each with its own tables | **[I]** |
| Company tenancy | Home Services (company roles), Beauty (context from the token subject) | **[I]**; Beauty sub-roles **[N]** |
| Rate limits | Home Services web filters; Beauty `ratelimit` module; OTP limits in Identity | **[I]**, per instance in the services |
| Security events | Home Services `trust` module, reported through the `SecurityEvents` interface | **[I]**; Home Services only |
| Incident register, risk rules, fraud cases | Home Services `trust` module | **[I]**, see `FRAUD_ENGINE.md` |
| Moderation and restrictions | Home Services and Beauty, separately | **[I]** in part, see `MODERATION.md` |
| Verification of companies and specialists | Home Services `onboarding`, `catalog` | **[I]** in part, see `TRUST_PLATFORM.md` |
| Control screens "Security & Trust" | `apps/zangar_control` | **[I]**, Home Services data |
| App lock | `packages/zangar_app_lock`, used by the four apps | **[I]**, device behaviour **[U]** |

## Cross-service limits

- Security events, incidents and fraud rules do not receive anything from Beauty, Identity or Feature Flags **[N]**.
  The incident register can be used by hand for any of them.
- Operators, client blocks and suspensions are separate in Home Services and Beauty; an action in one does not apply in
  the other.
- There is no event bus between services for security signals **[N]**.
- With database shard routing (off by default), security events stay on the shard that served the action and Control
  reports gather them; the report has a row cap (`NEXT_TASK.md`, `docs/database/SHARD_ROUTING.md`).

## Records

`security_event`, incident timeline, risk rule versions, signals and fraud case history are append-only by database
trigger (`V96__security_trust.sql`) **[I]**. No retention or archival policy exists for them **[N]**.

## Delivery chain

Secret scan, Java dependency scan, image scan and signing run in GitHub Actions; infrastructure is Terraform for Render
and Neon (`architecture/standards/infrastructure-standard.md`). Only DEV environments are defined in
`infrastructure/terraform/environments`; there is no PROD environment **[N]**. Gaps: `SECURITY_TEST_MATRIX.md`,
`PRODUCTION_READINESS.md`.
