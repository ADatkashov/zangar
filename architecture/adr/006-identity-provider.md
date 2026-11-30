# ADR-006: OIDC identity provider

Status: Accepted provisionally; spike acceptance criteria below must pass before production use.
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
