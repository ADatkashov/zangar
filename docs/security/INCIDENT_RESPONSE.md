# Incident response

Draft process (2026-12-29). Response times, an on-call rota, legal notification duties and a tested exercise do not exist
yet **[N]**. Never put secrets, tokens, phone numbers or other personal data in issues, incident titles or reasons. This
repository is public: record unfixed weaknesses only in general terms.

## Lifecycle

| Step | Do |
|---|---|
| Detect | Alerts files (deployment of monitoring is unverified), security events, fraud cases, scans, reports from people |
| Triage | Open an incident: `POST /api/v1/control/security/incidents` (`SECURITY_MANAGE`, super_admin); category, severity P0-P3 |
| Contain | Use the runbook below; move status `OPEN -> TRIAGED -> CONTAINED` |
| Eradicate and recover | Fix, deploy, verify; `RESOLVED` |
| Review | Cause, timeline, follow-ups; `CLOSED` |

Severity guide (proposed, needs owner approval): P0 active compromise or data exposure; P1 likely or contained
compromise; P2 limited abuse; P3 hygiene. The owner decides on notifying users or authorities.

The API exists in Home Services code on this branch; deployment is unverified. It covers all services as a register only.
If it is unavailable, keep a private record.

## Tools that exist

| Need | Tool |
|---|---|
| Investigate | `GET /api/v1/control/security/{events,summary,fraud-cases,rules}`, `GET /api/v1/control/audit-log`, Identity events, hosting logs (by correlation id) |
| Stop an operator | `POST /api/v1/control/admins/{subject}/deactivate` or `PUT .../role` (Home Services and Beauty have separate tables) |
| Stop a client ordering (Home Services) | `POST /api/v1/control/clients/{subject}/block` |
| Stop a specialist or company | Home Services `PUT /api/v1/control/specialists/{id}/restriction`; Beauty `POST /api/v1/control/{partners,specialists,services}/{id}/suspend` |
| Remove a company member | `DELETE /api/v1/partner/members/{id}` (company owner, Business app) |
| Switch a gated feature | `PUT /api/v1/control/feature-flags/{key}` |
| Accounts and sessions | Keycloak admin (disable user, log out sessions, events), by an identity administrator with the edge secret |
| Roll back | `home-services-deploy.yml` mode `rollback`; Identity Deploy with the previous digest |

A client block stops ordering only; it does not end sessions. Access tokens stay valid up to 5 minutes after revocation.
Rotations, Terraform apply and production changes need the authority described in `AGENTS.md`.

## Runbooks

### Compromised account
1. Identity admin: disable the user or log out all sessions; remove unknown passkeys or authenticators.
2. Block the client (Home Services) if orders are abused. Check events and orders for the subject.
3. Confirm the phone is under the owner's control before re-enabling. A SIM swap needs manual identity checks (no procedure yet).

### Compromised operator
1. Deactivate in Home Services **and** Beauty operator tables. 2. Disable in Keycloak and log out sessions; reset password
and second factor. 3. Remove from bootstrap super admin configuration if listed. 4. Review audit logs and reverse changes
(roles, restrictions, moderation, flags, finance). 5. Rotate any secret the person could read.

### Data breach
1. Record P0/P1, preserve logs early (provider log and history windows are short). 2. Contain with the tools above; take
the affected service or feature offline if needed (owner decision). 3. Establish data categories, subjects and period
(`DATA_PRIVACY.md`). 4. Owner and legal counsel decide on notifications.

### Secret leak
1. Rotate first, then clean up; removing from Git history is not enough. 2. Where: database password (`Identity DB
Provision` rotate; service DB roles via the DB provision scripts/Terraform), OTP pepper (`Identity Render Secrets`),
OIDC client secrets (Keycloak), payment webhook, storage, push and SMS credentials (provider, then hosting secret store),
signing key (add a new Keycloak key, remove the old one, expect forced sign-ins). 3. Check use since exposure.
4. Run the `Secret Scan` workflow.

### Fraud attack
1. Review fraud cases and events; decide `CONFIRMED` or `FALSE_POSITIVE` (this restricts nobody by itself).
2. Block or restrict confirmed actors. 3. Lower rule thresholds or use `MANUAL_REVIEW` (`PUT .../security/rules/{key}`).
4. SMS pumping: follow `platform/identity/docs/runbooks.md`; do not raise limits during an attack.

### API abuse
1. Identify caller and route from `write_rate_limited` and `access_denied` events and logs. 2. Disable the account or
client. 3. Tighten `zangar.security.write-rate-limit-per-minute` / `...-global-per-minute` (Home Services, needs a
restart; a low global limit also hurts real users). 4. No managed WAF or edge rate limit is in place **[N]**.

### Dependency vulnerability
1. Run the `Dependency Scan` workflow; check which jar or image ships it. 2. Upgrade or pin a fixed version; any ignore
entry in `.trivyignore.yaml` needs a reason. 3. Merge on green CI, deploy the affected service only, verify the image digest.

### Tenant isolation failure
1. Treat as P0/P1. 2. Disable the affected route by rollback or a flag where one gates it. 3. Use logs and audit tables to
list which companies' data was read or changed (read access is not audited everywhere). 4. Fix with a cross-tenant test
(`SECURITY_TEST_MATRIX.md`). 5. Follow the data breach runbook if data crossed tenants.

### Unauthorized data access
1. Identify actor, permission used and records (audit log, events, logs). 2. Remove the access (role, membership,
operator, session). 3. If the permission model allowed it, fix and add a matrix test. 4. Follow the data breach runbook.
