# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/` (`V1` baseline, `V2` Beauty core, `V3` appointments, `V4` reviews/completion, `V5` notification state, `V6` catalog media, `V7` push, `V8` multi-service visits, favorite salons, direct payment, `V9` specialist invites and account history)

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

Implemented: seeded Beauty categories, authenticated catalog reads, Control partner creation, tenant-scoped salon services/specialists/weekly schedule, Pro me/availability, duration/buffer-aware slots, idempotent Consumer appointments, Business confirm/decline/assign/cancel/start/complete/no-show/reschedule, Pro accept/decline/start/complete, specialist time-off, appointment events, database exclusion constraints against overlapping specialist/consumer intervals, idempotent completion confirmation, moderated Consumer reviews (published-only moderation reads for Partner/Pro/Control), the Control appointment registry without consumer identity, derived Consumer/Business/Pro notification feeds with per-subject monotonic read markers, and private S3-compatible catalog media (presigned reserve→PUT→confirm for service galleries, specialist photos and partner logos; honest 503 when storage is not configured).

## Client V2 contract

- **Guests** (no token, GET only): `/api/v1/public/categories`, `/salons`, `/salons/{id}`, `/salons/{id}/reviews`. Only active salons; the list needs at least one bookable service. Unknown values are `null`; ratings count published reviews only; reviews carry no author. Salon description and phone are not stored, so they are not returned.
- **Favorites**: `GET /api/v1/consumer/favorites/salons`, `PUT`/`DELETE .../{id}`, idempotent.
- **Booking**: `serviceId` or `serviceIds` (1..10 services of one salon, at most 480 minutes of work). Price, duration and buffers are summed by the server and every item is snapshotted. No service-to-specialist relation exists: every bookable master of the salon can take every service.
- **Capacity**: writers hold a per-salon advisory transaction lock. A visit is accepted only if it and every overlapping "any master" visit can each get one master for the whole time; exclusion constraints still protect each master and consumer.
- **Direct payment** (rules of ADR 019, commission 0): consumer `GET`/`PUT /api/v1/consumer/appointments/{id}/payment` (`cash`, `transfer`, `partner_qr`) and `POST .../payment/claim` after the visit; only the own salon calls `GET /api/v1/partner/appointments/{id}/payment`, `POST .../confirm`, `POST .../reject` (disputed). History is append-only and a confirmed payment is final. No PSP, no money moves through ZANGAR.

## Specialist accounts and salon editing

- `POST /api/v1/partner/specialists/{id}/invite` returns a single-use code once (80 random bits, 72 h, stored as SHA-256; a new code replaces the old one). The salon hands it to the person; `POST /api/v1/pro/invite/accept` `{code}` links the signed-in `pro` account. Every unusable code answers `404 invite_invalid`; five refusals per account in 15 minutes give `429`. `DELETE .../invite` revokes, `DELETE .../account` unlinks. History is append-only.
- The code proves the link, not the `pro` realm role: the account must already hold it (Identity provisions Pro accounts). Phone matching (as in Home Services) is not used because the phone claim is not in access tokens and Beauty has no Identity admin client.
- `PUT /api/v1/partner/me` edits name, address and location (not city or timezone); `PUT /api/v1/partner/specialists/{id}` renames, deactivates or reactivates.
- Time off and deactivation are refused with `409 has_active_bookings` while a live booking needs the specialist.
- Appointment status changes accept an optional `?expectedVersion=`; a stale value gives `409 stale_version`.

## Not implemented

Business onboarding, disputes and support threads, chat, Beauty UI, online (PSP) payment, returns of direct payments, a final price above the booked one for `from` services, payment notifications, salon payment requisites (QR or transfer details).

ADR 013 applies when online checkout is added: implement it in Beauty-owned tables and API. Never read Home Services financial tables.
