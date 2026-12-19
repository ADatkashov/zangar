# Home Services: commercial launch blockers

Status as of 2026-12-14 (main `de837b5`, API 1.46.0, 218 operations, Flyway V1–V32 on DEV). The MVP runs on DEV only. This list says what stands between DEV and real customers.
Each line has its evidence level: **verified** (proven by a CI or DEV run), **repo search** (looked for it, did not find it), **owner** (needs an owner decision or account action, not code).

## Infrastructure (nothing exists outside DEV)
- No PROD environment. Everything runs on Render Free, Neon Free and one shared Keycloak. Free instances sleep and restart: a DEV fixture run failed with `expired_code` while Identity woke up (verified, run 47894513611). **owner**: paid plans for PROD (not allowed by AGENTS.md without separate authorization).
- PROD would be created with Terraform only (infrastructure standard). Apply is owner-gated. No PROD plan has been written.
- Backups and restore drills for the Home Services database: not exercised (repo search found an Identity DR workflow only).
- Monitoring and alerting: none found in the repo for Home Services (repo search).
- Object storage: only the DEV bucket `zangar-dev-photos` on Cloudflare R2 (verified). A PROD bucket, its access keys, and a lifecycle rule that removes never-confirmed uploads are missing. **owner**.

## Identity and security
- SMS on DEV is still the fake provider (`ZANGAR_SMS_PROVIDER=fake`). Real providers are implemented behind the same seam (AutoCall incl. Telegram with SMS fallback, Mobizon SMS; PR #253) and fail closed without keys, but no vendor account/token exists yet. Activation steps: `platform/identity/docs/owner-actions.md` §4. **owner**.
- The Keycloak bootstrap admin password leaked into two CI logs (runs 47702919019, 47703081546). The owner accepted the risk for DEV only and deferred rotation. It must be rotated before PROD or any real user data. **owner**.
- Control signs in by phone and a fixed test code on DEV (ADR-007 amendment). That exception must not exist on PROD; Control needs password plus TOTP there.
- No external security review or penetration test.
- Write-side abuse limits: anonymous public reads are rate-limited per IP, OTP issuance is limited in Identity (5/phone/hour, 20/IP/hour, 5 attempts), and authenticated writes now have a token-keyed budget plus a global ceiling (`WriteRateLimitFilter`, 300/min/token and 5000/min global by default, configurable). Remaining: per-endpoint stricter budgets for the most abusable creates (orders/reviews) before PROD.
- **PROD must run with `SPRING_PROFILES_ACTIVE=prod`.** That profile activates `ProductionConfigGuard`: startup is refused unless `ZANGAR_API_DOCS_PUBLIC=false`, issuer/JWKS are https on a non-local host, `OIDC_ALLOWED_CLIENTS` is set, the payment provider is not `mock` (and has a webhook secret when enabled), geo/routing use a configured provider instead of the public Nominatim/OSRM demo servers, and no unsafe actuator endpoint is exposed. Tested in `ProductionConfigGuardTest`. Without the profile none of these checks run and the DEV defaults apply.
- `/v3/api-docs` is gated by `ZANGAR_API_DOCS_PUBLIC` (default `true` for DEV deploy verification). PROD must set it to `false` so the schema requires a valid token (gate implemented + tested; the PROD env value is part of the launch checklist).

## Product gaps
- Payments are **mock-only on DEV**: the full intent/confirm/cancel/refund lifecycle, a simulated settlement ledger (V25), partner finance summary (API 1.44.0) and a signed PSP webhook endpoint exist, but no real PSP is connected. A pilot PSP needs an owner TOO/IP, bank account, contract and merchant keys (selection research: `docs/payments/PSP_SELECTION_KZ.md`). The provider seam means DEV stays mock and PROD swaps the adapter. **owner**.
- Push notifications: the owner Firebase project and the four Android apps exist; the server foundation (device registration, transactional outbox, retry worker, real FCM sender behind `NOTIFICATIONS_PUSH_ENABLED`) merged in #571. Remaining: client wiring in the four apps and a verified real delivery on DEV (fake-provider tests prove the queue, not device delivery). Apps keep polling/pull-refresh until delivery is device-verified.
- Multi-employee companies are not modelled: `partner_member` has no role (owner/manager/dispatcher) and there is no employee invite flow (Business ref 68 / blocker B13). Every linked member currently has identical partner rights. **owner** (role semantics).
- Customer contact: neither Business nor Pro sees the customer's phone. B2 shipped a masked display name plus a platform-mediated call-through session on DEV (mock provider, PR #348); a real call provider and any direct phone exposure remain an **owner** privacy decision.
- No transactional outbox / domain-event publication yet (Constitution §8): booking events are audit rows in the same database, not published events. Relevant when a second consumer service appears.
- No privacy policy, terms of service or personal-data retention rules found in the repo (repo search). Photos of homes are personal data. Delete-account (Client ref 47) is blocked on this retention decision. **owner / legal**.
- Kazakh texts have not been reviewed by a native speaker. **owner**.
- Maps: DEV runs the owner's KUNDE Maps stack (PMTiles/MapLibre, ADR-010). Production tile/search hosting needs the owner provider decision (self-host after the recorded search fixes, or a licence); public Nominatim/OSRM demo endpoints must not serve PROD.

## Apps and evidence
- Only debug-signed DEV APKs exist (CI). No release signing, store listings, or iOS builds.
- Default `homeServicesUrl`/issuer dart-defines point at DEV: a release build without defines silently talks to DEV (repo search). Must be hardened before store builds.
- Real-device acceptance has not happened. Emulator captures exist for the main flows per role (guest mode, checkout, orders, Business tour, Pro lifecycle, security hub), but the rebuilt Business/Pro homes are not yet DESIGN_VERIFIED by side-by-side capture comparison, and there is no single-order multi-role UI E2E (Client order → Business accept/assign → Pro lifecycle → Client confirm/pay/review in one chain); the chain is covered at API level (`LifecycleApiTest`) and per-role on fixtures.
- Accessibility and 200% text scale are covered by widget tests; no screen-reader pass on a device.

## Not blockers (done and verified)
Booking flow incl. the 30-minute decision deadline with server-side auto-decline (V31); photo evidence on R2 (reserve, upload, confirm, content check, expiry, view URLs); estimates with line items (V23); dispute/support threads (V22/V24); payments lifecycle on the mock provider incl. settlement ledger and refunds (V21/V25); account security sessions/passkeys live on DEV (Keycloak self-check in the deploy workflow is gating since PR #346 — a broken Admin REST proof now fails the step instead of printing a warning on green); guest catalog/home/geo reads; KUNDE Maps checkout rendering captured on the emulator; least-privilege runtime DB role; signed images deployed by digest; DEV equals main at `005c22b` (218 operations live-verified 2026-12-13; the specialty addition of #350 deploys with the next wave).
