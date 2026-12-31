# Security & Trust production readiness

**Not ready for production.** Assessment from the repository (2026-12-30), no deployed environment tested by this
review. Nothing is PRODUCTION_READY. This is not a compliance statement; legal compliance has not been assessed.
General Home Services launch blockers: `services/home-services/LAUNCH_BLOCKERS.md` (dated; partly superseded by code).

Statuses: NOT_STARTED, IN_PROGRESS, IMPLEMENTED, LOCALLY_VERIFIED, CI_VERIFIED, DEV_VERIFIED, PRODUCTION_READY, BLOCKED.

## Gate

| Requirement | Status | Note |
|---|---|---|
| PROD environment defined in Terraform | NOT_STARTED | only DEV environments; apply is owner-gated |
| Branch protection on `main` | BLOCKED | ruleset file exists; owner applies it |
| Open P1 findings closed | IN_PROGRESS | `SECURITY_AUDIT.md` |
| Deny-by-default access and role matrices | IMPLEMENTED | `SECURITY_TEST_MATRIX.md` |
| Unsafe-configuration guard | IMPLEMENTED | Home Services, Beauty; runs only with the `prod` profile |
| Operator MFA enforced | NOT_STARTED | DEV is single factor |
| Least-privilege identity admin accounts | NOT_STARTED | |
| Real SMS with abuse controls verified behind the real proxy chain | BLOCKED | no provider account connected |
| Secret scanning | IMPLEMENTED | `secret-scan.yml`; rotation is manual |
| Dependency and image scanning, signed images | IMPLEMENTED | per-service image coverage unverified |
| SAST, DAST, mobile security testing | NOT_STARTED | |
| External penetration test | NOT_STARTED | |
| Shared or edge rate limiting, WAF | NOT_STARTED | |
| Load balancer verifies backend certificates (Kazakhstan platform) | BLOCKED | owner accepts or rejects the risk: per Yandex documentation the ALB does not, so an impostor inside the VPC stays possible if security groups, routing or the account are compromised. Traffic is encrypted (`docs/infrastructure/DEPLOYMENT.md`, not applied). Change audit of target groups, routes and security groups and least-privilege rights for them: not set up |
| Monitoring and alerting | IMPLEMENTED | alert files and `infrastructure/observability`; delivery on a deployment unverified |
| Security alerting (incidents, fraud signals) | NOT_STARTED | |
| Off-provider backups | BLOCKED | owner decision |
| Restore drill | IMPLEMENTED | `database-dr.yml`, synthetic local data only |
| Incident process exercised, on-call | NOT_STARTED | draft in `INCIDENT_RESPONSE.md` |
| Security Operations screens against a running backend | NOT_STARTED | fake API only so far |
| Client account security screen | DEV_VERIFIED | capture `design/verification/client/dev-2026-12-22/client-security.png`; screen only, not a security test |
| Release signing and store builds | IN_PROGRESS | release workflows exist; no production release verified |
| Verified app links, screenshot protection | NOT_STARTED | |
| Account deletion executed across all services | IN_PROGRESS | off by default; partial coverage |
| Retention periods, privacy notice, terms | BLOCKED | owner and legal decision |
| Data localisation and cross-border review | BLOCKED | legal assessment |
| Moderation and verification criteria, appeals | NOT_STARTED | `MODERATION.md`, `TRUST_PLATFORM.md` |

## Minimum sequence

1. Owner settings and decisions marked BLOCKED.
2. Close P1 findings; enforce operator MFA.
3. Create PROD through Terraform with the `prod` profile; verify configuration on the deployment.
4. Verify monitoring, backups and restore there.
5. External security test and incident exercise.
6. Update this file only with committed evidence (run id, capture or report).
