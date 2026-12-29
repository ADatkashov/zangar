# ZANGAR task registry

Single list of the engineering-plan items with their current status and evidence. Statuses: **Done** (merged, evidence attached), **Partial**, **Blocked** (named blocker), **Not started**, **Unknown** (not re-checked on the date below). Update it together with `NEXT_TASK.md`; do not raise a status without evidence (PR, run id, capture path). Last reviewed: 2026-12-20.

## P0 — repository and CI

| Item | Status | Evidence / blocker |
|---|---|---|
| Real protection of `main` and required `ci-gate` | **Blocked** | Rulesets cannot be written from the agent sandbox (403). Owner imports `.github/rulesets/main.json`. `ci-gate` job exists and was green on every merged PR. |
| CI retries only for proven infrastructure failures | **Done** | `scripts/ci/retry_infra.py` (#594 and earlier); Docker Gradle step #651 `9dfa5d4`; DEV APK builds #652 `e1ffa53`. Tests in `tests/`. Emulator-boot failures are not covered. |
| Maven Central 429 from runners | **Blocked** | Comes in waves; `main` `91b3ba87` is fully green again. Owner decision still open: dependency mirror/cache. |
| Least-privilege permissions, action pinning | **Done** | CI stability review parts 1-3 (see `docs/history/NEXT_TASK_ARCHIVE_2026-12-19.md`); Dependabot coverage #603, #644. |
| Gradle dependency verification | **Blocked** | Needs a CI-generated metadata file per project; adopting it makes every Dependabot Gradle bump need a checksum update. Owner decision. |
| Dependabot backlog | **Partial** | 29 merged on owner instruction; #605/#608 (Java 25) held for the owner. |

## P1 — product and security

| Item | Status | Evidence / blocker |
|---|---|---|
| Fail-closed prod profile (Home Services, Beauty) | **Partial** | #598, #601 merged (`prod` profile guard). Making it fail-safe without the profile needs `ZANGAR_ENV=dev` set on DEV Render first (owner/Terraform). |
| Identity OTP, realm clients, Control BFF review | **Done** | Read-only reviews in `NEXT_TASK.md` history; no code change needed. |
| Presigned PUT signs `content-length` | **Partial** | #639 `ced6ad0`, CI green. Not verified against real R2/S3; first DEV upload per app needed. |
| Logs, headers, error handling, payment webhook review | **Done** | #656 `7a3e367`. Header behaviour not verified on a running service. |
| Object storage honest `storage_not_configured` | **Done** | Default `none` returns 503; reviewed 2026-12-19. Bucket lifecycle rule is owner/Terraform. |
| FCM push (server side, four apps) | **Partial** | Merged: #574, #578-#580, #582, #583, #595-#599. Read 2026-12-20: all four apps call `PushService.beforeSignOut()` on sign-out (revokes the device, always deletes the FCM token), `tokenRefreshes` re-registers on rotation, a notification settings screen exists in `zangar_push` with tests (`service_test.dart`, `settings_screen_test.dart`), templates RU/KK/EN in `docs/push-notification-matrix.md`. NOT verified: real delivery on a DEV phone with `firebase-admin` 9.12.0 and the `ZipException` root cause; per-app deep-link targets were not re-read. |
| Payments adapter contract, no fake PSP | **Partial** | Normalized signed webhook exists; no real PSP adapter. |
| Business RBAC | **Partial** | Reviewed 2026-12-20: platform roles and tenant isolation are in place and tested; roles inside a business do not exist (`partner_member.subject` is the primary key, no role column). ADR 015 accepted 2026-12-20; Steps 1-3 done (role column, `PartnerAccess`, endpoint gating, `/partner/access`, member list, role change with last-owner guard); step 4 invitations (phone-bound, single-use) and step 5 audit + Control API done; step 6 STAFF read scope (linked specialist, incl. disputes #703) and the STAFF masked-call scope (#676) done; app screens, SMS delivery (no provider, mock only) and DEV verification not done. |
| Product E2E across four apps | **Unknown** | `dev-app-login-capture.yml` exists; no fresh run recorded here. |
| Control completion (baseline `docs/control/CONTROL_AUDIT.csv`, 117 items) | **Partial** | Many screens merged (see archive); design status stays unverified until visual comparison evidence is attached. |
| SMS / Identity | **Done (reviewed)** | 6-digit OTP, TTL, cooldown, attempts and rate limits reviewed; real delivery on DEV not re-verified. |
| Maps | **Partial** | Re-read 2026-12-20: `GeoProviderConfiguration` picks exactly one geo and one route provider (KUNDE URLs when set, else Nominatim/OSRM demo); `ProductionConfigGuard` refuses the public demo servers under the `prod` profile (`ProductionConfigGuardTest`). Not verified on a running DEV service in this pass; PROD tile/search hosting is an owner decision (`LAUNCH_BLOCKERS.md`). KUNDE is not modified. |

## P2 — platform

| Item | Status | Evidence / blocker |
|---|---|---|
| Refactor large files | **Partial** | Control use cases moved out of `BookingService` into `ControlService` (behaviour unchanged, 1421 -> 1300 lines; verified by CI only). Continued by the architecture programme (R2 specialists/disputes extraction, `BookingAccess`; `BookingService` now ~660 lines, see `docs/engineering/REFACTORING_PROGRESS.md`); do not duplicate it. |
| ZANGAR Beauty completion | **Partial** | Media storage #559; rest not re-checked. |
| PROD Terraform, monitoring, load tests | **Not started** | Owner-gated (PROD, paid resources). |
| Android release, iOS readiness | **Not started** | |

## P3 — documentation and delivery

| Item | Status | Evidence / blocker |
|---|---|---|
| Short `NEXT_TASK.md` | **Done** | #654 `03ff273` (93 lines, archive in `docs/history/`). |
| Task registry | **Done** | This file. |
| Final DEV APKs (`ZANGAR-{Client,Business,Pro,Control}-DEV.apk`, one SHA, SHA-256, emulator smoke) | **Not started** | Needs green app builds on one `main` SHA; currently blocked by Maven 429 and emulator instability. |

## Beauty schema change requests (to agree with the database stream, ADR-024)

Beauty migrations are added only after the database stream agrees (owner, 2026-12-29). The Beauty stream writes nothing
into `platform/db-routing`, ADR-024, partitioning or existing migrations. Requested on 2026-12-29, additive only,
`beauty_db`, numbers from V14 (V13 is taken), not yet written:

| Need | Planned objects | Status |
|---|---|---|
| Specialist schedule, breaks, blocked intervals | new tables keyed by `specialist_id`, shard-local like `partner_schedule` | requested |
| Admin and walk-in booking | `appointment`: nullable consumer subject or a source column, client label | requested |
| Price list and add-ons per specialist | `specialist_service` (specialist, service, price, duration) | requested |
| Client name and masked phone for the salon (owner decision 2026-12-29) | `appointment`: nullable client name and masked phone snapshot | requested |
| Complaints and disputes on visits | new shard-local tables with their ownership rows | requested |

Each new table gets its row in `architecture/database/table-ownership.yaml` and grants in `ops/*.sql`.

## Rules that still hold

KUNDE is never modified. Product AI is out of scope. Consumer OTP is 6 digits from Keycloak. No secrets in Git, no unapproved paid resources, no bypass of branch protection.
