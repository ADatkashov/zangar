# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/` (`V1` baseline, `V2` Beauty core, `V3` appointments, `V4` reviews/completion, `V5` notification state, `V6` catalog media, `V7` push, `V8` multi-service visits, favorite salons, direct payment, `V9` specialist invites and account history, `V10` Control operators and audit log, `V11` moderation, `V12` `pro` role requests, `V13` partitioned history, `V15` city keys, `V20` client name and masked phone, `V21` specialist hours and breaks, `V22` visits entered by the salon, `V25` salon promo codes)

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

The partner cabinet API (`/api/v1/partner/**`) is gated by the platform flag `beauty.partner_cabinet` (ADR-023): set `FEATURE_FLAGS_URL` to the feature-flags service base URL. An unset URL or an unreachable flag service fails closed — partner endpoints answer `403 feature_disabled` while control and public surfaces keep working.

Implemented: seeded Beauty categories, authenticated catalog reads, Control partner creation, tenant-scoped salon services/specialists/weekly schedule, Pro me/availability, duration/buffer-aware slots, idempotent Consumer appointments, Business confirm/decline/assign/cancel/start/complete/no-show/reschedule, Pro accept/decline/start/complete, specialist time-off, appointment events, database exclusion constraints against overlapping specialist/consumer intervals, idempotent completion confirmation, moderated Consumer reviews (published-only moderation reads for Partner/Pro/Control), the Control appointment registry without consumer identity, derived Consumer/Business/Pro notification feeds with per-subject monotonic read markers, and private S3-compatible catalog media (presigned reserve→PUT→confirm for service galleries, specialist photos and partner logos; honest 503 when storage is not configured).

## Client V2 contract

- **Guests** (no token, GET only): `/api/v1/public/status`, `/categories`, `/salons`, `/salons/{id}`, `/salons/{id}/reviews`, `/salons/{id}/slots`, `/next-slot`, `/specialists`. Only active salons; the list needs at least one bookable service. Unknown values are `null`; ratings count published reviews only; reviews carry no author. Salon description and phone are not stored, so they are not returned.
- **Favorites**: `GET /api/v1/consumer/favorites/salons`, `PUT`/`DELETE .../{id}`, idempotent.
- **Booking**: `serviceId` or `serviceIds` (1..10 services of one salon, at most 480 minutes of work). Price, duration and buffers are summed by the server and every item is snapshotted. No service-to-specialist relation exists: every bookable master of the salon can take every service.
- **Capacity**: writers hold a per-salon advisory transaction lock. A visit is accepted only if it and every overlapping "any master" visit can each get one master for the whole time; exclusion constraints still protect each master and consumer.
- **Direct payment** (rules of ADR 019, commission 0): consumer `GET`/`PUT /api/v1/consumer/appointments/{id}/payment` (`cash`, `transfer`, `partner_qr`) and `POST .../payment/claim` after the visit; only the own salon calls `GET /api/v1/partner/appointments/{id}/payment`, `POST .../confirm`, `POST .../reject` (disputed). History is append-only and a confirmed payment is final. No PSP, no money moves through ZANGAR.

## Specialist accounts and salon editing

- `POST /api/v1/partner/specialists/{id}/invite` returns a single-use code once (80 random bits, 72 h, stored as SHA-256; a new code replaces the old one). The salon hands it to the person; `POST /api/v1/pro/invite/accept` `{code}` links the signed-in account (`consumer` or `pro`) and answers with `proRole`. Every unusable code answers `404 invite_invalid`; five refusals per account in 15 minutes give `429`. `DELETE .../invite` revokes, `DELETE .../account` unlinks. History is append-only.
- The code proves the link, not the `pro` realm role: the account must already hold it (Identity provisions Pro accounts). Phone matching (as in Home Services) is not used because the phone claim is not in access tokens and Beauty has no Identity admin client.
- `PUT /api/v1/partner/me` edits name, address and location (not city or timezone); `PUT /api/v1/partner/specialists/{id}` renames, deactivates or reactivates.
- Time off and deactivation are refused with `409 has_active_bookings` while a live booking needs the specialist.
- Appointment status changes accept an optional `?expectedVersion=`; a stale value gives `409 stale_version`.

## The `pro` role after an invite

The code proves the link; the `pro` realm role opens the Pro app. When the accepting token lacks it, a fresh redemption stores a request (`pro_role_grant`) and assigns the role through Keycloak. `proRole` is `granted` (obtain a new token), `pending` (retried every 30 s with exponential backoff up to 1 h, and on a repeated accept) or `not_requested`. Only `pro` is ever assigned and nothing is ever removed: unlinking or deactivating a specialist keeps the role, while the Pro API stays closed because it needs a linked, active specialist. A request is cancelled if the account is unlinked first and waits while the salon or specialist is suspended. Replaying an old code does not restore a role an operator removed.

Disabled unless all of these are set (then requests stay `pending`):

| variable | value |
|---|---|
| `KC_BASE_URL`, `KC_REALM` | Keycloak base URL and realm (DEV: `zangar-dev`) |
| `KC_ROLE_CLIENT_ID` | `zangar-beauty-roles` |
| `KC_ROLE_CLIENT_SECRET` | secret store only |
| `KC_PRO_ROLE_ID` | id of the realm role `pro` (the client cannot read it) |
| `KC_EDGE_SECRET` | needed where the admin plane is guarded (DEV) |

The client and its least-privilege permissions are declared in `platform/identity` (see its README for provisioning).

## Control: operators, audit, moderation

- ADR-016 in Beauty's own database. Every `/api/v1/control/*` call needs the realm role `control`, the audience `zangar-control-api` and, except `GET /control/me`, an operator permission. `super_admin` has all; `catalog`: `CATALOG_WRITE` (register salons, moderate) and `ORDERS_READ`; `analyst`: `ANALYTICS_READ` (dashboard) and `ORDERS_READ`; `support`, `finance`: `ORDERS_READ`.
- **Bootstrap:** no operator is seeded, so by default every Control call except `/me` answers 403. Set `ZANGAR_CONTROL_BOOTSTRAP_SUPER_ADMINS` (comma-separated Keycloak `sub` values; deployment configuration, never Git) on the service; those subjects then assign others through `/control/admins`. Home Services assignments are not read.
- Every Control write is recorded in `control_audit_log` (append-only) in the same transaction; `GET /control/audit-log`.
- **Moderation:** `POST /control/{partners|specialists|services}/{id}/suspend` (reason required) and `/restore`. A suspended salon or service leaves every public and catalog read and takes no new booking or reschedule; a suspended specialist is `restricted` (ADR-011: no bookings, Pro API answers `account_restricted`). Existing bookings stay visible and the salon can still manage them.

## Booking rules, lists, reports and operations

- Lead time, cancellation window, early start, request expiry, booking limit, rate limits, the `beauty.enabled` switch and metrics: `../../docs/beauty/RUNBOOKS.md`.
- Appointment lists take `from`, `to` (salon-local dates), `page`, `size` (max 200) and answer `X-Has-Next`. Without `from`, page 0 holds the newest visits.
- `GET /api/v1/partner/reports/finance`, `GET /api/v1/control/analytics`: figures from bookings and confirmed direct payments, no client identity.
- `GET /api/v1/{consumer|partner|pro}/realtime/events`: cursor replay of appointment changes.

## Salon promo codes (ADR-025)
Behind the platform flag `beauty.promo_codes` (not seeded: off). A salon account creates, lists and deactivates its codes (`/api/v1/partner/promo-codes`); the client previews a code (`POST /api/v1/consumer/promo-quote`) and applies or removes it on the appointment (`PUT|DELETE /api/v1/consumer/appointments/{id}/promo`). The discount is funded by the salon (ZANGAR and shared funding are refused), lowers the direct-payment amount, is redeemed when the salon confirms the payment and released on cancel, decline, no-show or expiry. Codes apply to fixed prices only.

## Global data channel (ADR-025)
Off by default and not activated anywhere. `ZANGAR_GLOBAL_ENABLED=true` needs `ZANGAR_PLATFORM_CORE_URL`,
`ZANGAR_GLOBAL_TOKEN_URL`, `ZANGAR_GLOBAL_CLIENT_ID`, `ZANGAR_GLOBAL_CLIENT_SECRET` (an Identity client that
platform-core maps to `beauty`: `zangar-svc-beauty`; on DEV see the platform-core README, "Global Channel DEV"). Enable platform-core's modules first: a refused type is retried ten
times and then becomes a dead letter.

The channel alone carries only Control audit events to the central security audit: operator account ids, the action and
the id of what it was done to, no names, contacts or tokens. The parts that copy data have their own switches, each off
by default and each needing the channel (startup fails otherwise):

| Switch | On, Beauty |
|---|---|
| `ZANGAR_GLOBAL_IDENTITY_ENABLED` | sends Control operators, devices with push tokens and push preferences; reads `identity-beauty`; answers, carries out and replays account deletions |
| `ZANGAR_GLOBAL_COMPANIES_ENABLED` | sends salon profiles with city and members |
| `ZANGAR_GLOBAL_CITIES_ENABLED` | reads `cities`; a new salon needs a known, active city, which also gives its default time zone |

- Events are queued in the business transaction (`global_outbox`, per shard). Projections live on the primary shard;
  of `identity-beauty` only push opt-outs, superseded installations, pending deletions and erasures are kept.
- Deletion: `blocked` (`active_booking`, `business_member`, `operator_role`, `specialist_account`) or `cleared`; on the
  account tombstone `beauty_erase_subject` removes devices, preferences, notification state, favorites, refused promo
  code attempts, contact snapshots, links and memberships on every shard, then `acknowledged`. Visits, payments, promo
  code redemptions, reviews and append-only journals stay under the pseudonymous account id; how long redemptions are
  kept is an open retention decision. Beauty never asks for a deletion: it has no such endpoint. The ids
  of erasures carried out are kept in `global_erasure_log` and sent again after a platform restore
  (platform-core README, "Restore").
- Backfill: raise `ZANGAR_GLOBAL_BACKFILL_GENERATION` above the stored one (0 = none). Paged, resumes after a crash.
  When it is done, every `ZANGAR_GLOBAL_RECONCILE_INTERVAL` the rows are compared with platform-core, sent again where
  they differ, and counts and a SHA-256 of the ids are logged (`zangar.global.reconciliation.differences`). Salons are
  compared by id only; a profile only the platform has is reported, not removed.
- Rollback: switch a part off. Nothing more of it is queued, read or validated, and this database stays the source of
  truth. Events already queued are still sent while the channel itself is on; opt-outs already received keep applying
  until the channel is off. After switching on again raise the backfill generation. A removal made while identity was
  off (a revoked device) is found by reconciliation. While identity is off, Beauty answers no deletion, so deletions
  that require it stay pending.

## Not implemented

Business onboarding, disputes and support threads, chat, Beauty UI, online (PSP) payment, returns of direct payments, a final price above the booked one for `from` services, payment notifications, salon payment requisites (QR or transfer details).

ADR 013 applies when online checkout is added: implement it in Beauty-owned tables and API. Never read Home Services financial tables.
