# ADR-006: OIDC identity provider

Status: Accepted. Provider selection and fallback remain here; platform design, clients, tokens and operations are in ADR-007 (supersedes the spike-only parts). Spike code `spikes/identity/` is superseded by `platform/identity/tests` (all 18 spike checks have equivalents there, with refresh-family revocation and organizations no longer INFO-only).
Date: 2026-11-30

Context: Four apps (Consumer, Business, Pro, Control), phone-first consumers (Kazakhstan), multiple organizations, per-service JWT validation. No home-grown password or token storage.

Options: Keycloak 26.x (Apache-2.0, Java, PostgreSQL), ZITADEL (Go, PostgreSQL only, AGPL-3.0, built-in SMS OTP and organizations), hosted CIAM (Auth0/Cognito: per-MAU cost, vendor lock-in). Comparison inputs come from vendor/third-party comparison pages and must be confirmed against official docs in the spike; no feature below is treated as verified yet.
| Criterion | Keycloak | ZITADEL |
|---|---|---|
| Render + Neon fit | Container on Render needs >=1 GB RAM plan (paid); own Neon database; Java startup slow | Lighter Go binary; needs PostgreSQL (Neon) and a paid Render instance as well |
| Phone auth | SMS OTP via community SPI/custom authenticator (to build/vet) | Reported built-in SMS OTP (needs SMS provider) |
| Organizations | Native organizations since 26 (verify) | Native multi-org model |
| RBAC, JWT, logout, sessions | Mature; realm roles/client roles, back-channel logout, session admin | Supported (verify details) |
| Refresh token rotation | Supported via revoke-refresh-token setting (verify) | verify |
| Operations | Larger operational surface, session cache clustering | Lighter, stateless nodes reported |
| Licence | Apache-2.0 | AGPL-3.0 (obligations if modified) |

Decision: Keycloak is the primary provider, as requested by the owner, with ZITADEL as the pre-agreed fallback. Services depend only on standard OIDC (issuer + JWKS, `roles`/organization claims), so the provider is replaceable without service code changes. Self-hosted DEV instance is not provisioned until Terraform state/credentials exist; no paid resource is created by this ADR.
Spike acceptance (Keycloak, run locally/CI with Testcontainers): authorization-code+PKCE for mobile; refresh rotation with reuse detection; back-channel logout; organization claim in access token; phone OTP authenticator feasibility; realm export as code. If phone OTP or organization claims fail, switch to ZITADEL and update this ADR.
Security foundation: resource servers validate issuer, audience, signature, expiry locally (implemented in the Spring template); authorization stays in each backend (role and resource-level, cross-organization negative tests required per service); no passwords or refresh tokens stored by ZANGAR code.

## Spike results (2026-12-01, CI workflow "Identity Spike", Keycloak 26.8.2, `spikes/identity/`)
Verified against a real Keycloak (18/18 checks, run 46648776214 successor; see NEXT_TASK.md for the exact run id): discovery advertises S256; wrong PKCE verifier rejected; authorization code + PKCE exchange; JWT validated locally (RS256/JWKS, issuer, audience, exp); realm role -> `roles` claim; tenant claim `org_id` from an admin-only user attribute; authorization code single-use; refresh token rotation with reuse detection (replayed old token rejected and the newer token also revoked, i.e. family revoked); RP logout and admin session revoke both invalidate refresh; Keycloak organizations endpoint available (200) with `organizationsEnabled`; the Spring template accepts valid tokens, returns 401 for missing/tampered tokens and 403 for a consumer on a control-only endpoint, 200 for the control role.
Findings that changed our configuration: (1) an imported realm that defines `clientScopes` has no built-in scopes, so `sub` needs an explicit mapper; (2) Keycloak 24+ user profile drops undeclared attributes: `org_id` must be declared admin-editable only (users must not self-assign a tenant); (3) the template now also requires the `aud` claim (`OIDC_AUDIENCE`), found missing during the spike; (4) code replay revokes the tokens issued from that code.
NOT verified: SMS OTP (no paid SMS service used; feasibility remains a custom authenticator/SPI or an external provider), Keycloak on Render (memory/cost), production hardening (HTTPS, hostname, clustering), organization membership claim from the organizations feature (spike used the attribute mapper), ZITADEL equivalent spike.
