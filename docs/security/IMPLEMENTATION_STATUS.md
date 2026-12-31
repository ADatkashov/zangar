# Security & Trust platform: implementation status

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED, LOCALLY_VERIFIED, CI_VERIFIED, DEV_VERIFIED, PRODUCTION_READY, BLOCKED.
Nothing here is PRODUCTION_READY.

| Component | Status | Evidence / limit |
|---|---|---|
| Security audit | LOCALLY_VERIFIED | `SECURITY_AUDIT.md`; static review, no DEV testing |
| Hardening batch 1 | LOCALLY_VERIFIED | Home Services 547 tests, 0 failures, 1 skipped; identity package, BFF, feature flags, Beauty, template and repository tests green; Client, Business, Control analyze and tests green |
| Java dependency scan | IMPLEMENTED | `.github/workflows/dependency-scan.yml`; same scan run locally, 0 findings |
| Security events, incidents, monitor-only fraud rules (backend) | LOCALLY_VERIFIED | Home Services 642 tests, 0 failures, 1 skipped; API in `services/home-services/SECURITY_TRUST_API.md`; not deployed; no event retention yet |
| Company member removal (backend and Business app) | LOCALLY_VERIFIED | Home Services suite; Business "Company members" screen with widget tests and headless captures (fake API); not on DEV or a device |
| Security documentation | IMPLEMENTED | Threat model, authorization matrix, identity, data privacy, incident response, test matrix; runbooks not exercised |
| Security policies (versioned, second-operator approval, rollback; V131) | LOCALLY_VERIFIED | Records only, nothing enforces the texts; none written; not DEV verified |
| Control «Roles and permissions» and «Deletion requests» (read only) | LOCALLY_VERIFIED | Fake API and local tests; not deployed |
| Account restrictions and appeals (V121) | CI_VERIFIED, merged (#1103) | No Pro/Client screens |
| Trust and verification center, manual provider (V122) | CI_VERIFIED merged (#1103) | No Pro/Business screens; documents of current role holders are not erased |
| Own-data export and policy acceptance records (V123) | CI_VERIFIED merged (#1103) | API only; no legal text; no legal compliance claimed |
| Anti-fraud booking limit, ENFORCE off by default (V124) | CI_VERIFIED merged (#1103) | Client app has no text for the refusal |
| Moderation center | NOT_STARTED | Existing review and dispute moderation only |
| Security Operations Center in Control | LOCALLY_VERIFIED | "Security & Trust" section (summary, events, incidents, fraud cases, risk rules); widget tests with a fake API and headless captures; not tried against a running backend, not deployed |
| Control history of settings, catalogue and moderation changes | LOCALLY_VERIFIED | `GET /api/v1/control/configuration-log` (AUDIT_READ) and the audit tab; fake API only |
