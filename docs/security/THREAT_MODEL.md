# Threat model

Written 2026-12-29 from the code on this branch. No deployed environment was tested. This is not a compliance or
production-readiness statement. Open findings are tracked in `SECURITY_AUDIT.md`.

Markers: **[I]** implemented in code, **[N]** not implemented, **[U]** unverified (depends on settings or a deployment).

## Scope and trust boundaries

| Component | Role | Boundary |
|---|---|---|
| Client, Business, Pro, Control apps | Public OAuth clients | Untrusted device; holds tokens in the platform keystore |
| Control Web BFF (`apps/zangar_control/bff`) | Confidential client | Keeps operator tokens server-side; browser holds a session cookie |
| Identity (Keycloak, `platform/identity`) | Sign-in, tokens, sessions | Public endpoints; admin plane guarded |
| Home Services, Beauty, Feature Flags | Resource servers | Validate JWTs locally; own their data |
| PostgreSQL, object storage | Data | Reached only by services |
| External providers (geo, push, SMS, payments, AI) | Third parties | Outbound calls; payment webhooks inbound |
| GitHub Actions, Terraform, Render, Neon | Delivery | Holds deploy credentials |

Assets: accounts and sessions; personal data (`DATA_PRIVACY.md`); company (tenant) data; operator powers; money records;
audit trails; secrets; signed images.

## Actors

Anonymous caller; signed-in client; company member or specialist acting outside their scope; malicious or compromised
operator; fraudster using many accounts or SMS; thief of a device or session; supply-chain attacker; insider with
repository or provider access.

## Threats and controls

| Threat | Controls | Residual |
|---|---|---|
| Forged or wrong token | RS256, issuer, audience, expiry, subject, optional client allow-list **[I]** | Access tokens live up to 5 min after revocation; client allow-list value per environment **[U]** |
| One-time-code guessing, SMS abuse | Attempt, resend, per-phone and per-IP limits **[I]** | Behaviour behind the real proxy chain **[U]**; see audit |
| Stolen refresh token or device | PKCE, rotation with reuse revocation, keystore storage, no Android backup **[I]** | Screenshot protection, verified app links **[N]** |
| Access to another user's or tenant's data | Tenant derived from token subject; role matrices; 404 for foreign resources **[I]** | New endpoints rely on review and guard tests |
| Operator abuse | Separate audience, per-permission checks, append-only operator audit log **[I]** | MFA on DEV is relaxed; no city scoping; no two-person approval **[N]** |
| Request flooding | Home Services: anonymous read and authenticated write limits; Beauty: public reads and booking writes; in memory per instance **[I]** | Shared or edge rate limiting and WAF **[N]**; no in-app limit in Feature Flags, Geography or the Control BFF **[U]** |
| Fraudulent orders | Home Services signals and manual cases, monitor only **[I]** | No automatic blocking **[N]** |
| Payment callback forgery or replay | HMAC, amount check, event id de-duplication **[I]** | No payment provider is connected **[U]** |
| Malicious uploads | Private bucket, short-lived signed URLs, size and leading-byte check **[I]** | Malware scanning **[N]**; metadata stripping: see audit |
| Vulnerable dependency or image | Java dependency scan, image signing and verification on deploy **[I]** | Alerting and branch protection: see audit |
| Secret in repository | gitleaks on pull requests and `main` **[I]** | Provider-side rotation is manual |
| Data loss or destructive change | Separate migration and runtime DB roles; provider point-in-time history **[I]** | No off-provider backups **[N]** |
| Operator or admin takeover of Identity | Admin paths need an edge secret header **[I]** | State on the deployed origin **[U]** |

## Out of scope here

Physical security, staff endpoints, provider-internal security, legal assessment.

## Review triggers

New service, new role or permission, new external provider, payment activation, real SMS, first production release.
