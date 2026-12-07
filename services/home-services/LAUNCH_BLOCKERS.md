# Home Services: commercial launch blockers

Status as of 2026-12-07 (main `3cd2f60`). The MVP runs on DEV only. This list says what stands between DEV and real customers.
Each line has its evidence level: **verified** (proven by a CI or DEV run), **repo search** (looked for it, did not find it), **owner** (needs an owner decision or account action, not code).

## Infrastructure (nothing exists outside DEV)
- No PROD environment. Everything runs on Render Free, Neon Free and one shared Keycloak. Free instances sleep and restart: a DEV fixture run failed with `expired_code` while Identity woke up (verified, run 47894513611). **owner**: paid plans for PROD (not allowed by AGENTS.md without separate authorization).
- PROD would be created with Terraform only (infrastructure standard). Apply is owner-gated. No PROD plan has been written.
- Backups and restore drills for the Home Services database: not exercised (repo search found an Identity DR workflow only).
- Monitoring and alerting: none found in the repo for Home Services (repo search).
- Object storage: only the DEV bucket `zangar-dev-photos` on Cloudflare R2 (verified, smoke 47888567514). A PROD bucket, its access keys, and a lifecycle rule that removes never-confirmed uploads are missing. **owner**.

## Identity and security
- SMS is a FAKE provider on DEV. A real Kazakhstan SMS provider contract and sender registration are missing (`platform/identity/docs/sms-providers-kazakhstan.md`). **owner**.
- The Keycloak bootstrap admin password leaked into two CI logs (runs 47702919019, 47703081546). The owner accepted the risk for DEV only and deferred rotation. It must be rotated before PROD or any real user data. **owner**.
- Control signs in by phone and a fixed test code on DEV (ADR-007 amendment). That exception must not exist on PROD; Control needs password plus TOTP there.
- No external security review or penetration test.

## Product gaps
- No payments (documented in the service README). Prices are agreed in the app, money moves outside it.
- No push notifications found in the repo; the in-app notification feed exists (repo search).
- No privacy policy, terms of service or personal-data retention rules found in the repo (repo search). Photos of homes are personal data. **owner / legal**.
- Kazakh texts have not been reviewed by a native speaker. **owner**.

## Apps and evidence
- Only debug-signed DEV APKs exist (CI). No release signing, store listings, or iOS builds.
- Real-device acceptance has not happened. CI emulators screenshot the sign-in screens only; the screenshots of working screens come from widget tests with fake data.
- No multi-role end-to-end run on devices. The API-level DEV smoke covers consumer, partner, specialist and Control with a real photo round trip (verified).
- Accessibility and 200% text scale are covered by widget tests; no screen-reader pass on a device.

## Not blockers (done and verified)
Booking flow on DEV; photo evidence on R2 (reserve, upload, confirm, content check, expiry, view URLs); Client and Business photo viewing (tests); idempotent DEV fixtures (three runs); least-privilege runtime DB role; signed images deployed by digest.
