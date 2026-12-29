# Home Services API

Booking requests for home services (ADR-008 accepted by the owner on 2026-12-03). Spring Boot service started from
`templates/spring-service`; own database `zangar_home_services`, own workflow `.github/workflows/home-services.yml`,
contract `api/openapi.yaml`. **Not deployed anywhere yet**: see "Not done".

## What it does
| Who (role) | Operations |
|---|---|
| consumer | list services of a city, read a service, list slots of a day, create a booking request (`Idempotency-Key` required), list/read own requests, cancel own request |
| business | list own partner's requests, confirm / decline a pending request, create and list own offers |
| control | onboard a partner and link a business user (`POST /api/v1/control/partners`) |

Rules enforced by the server (and tested against real PostgreSQL):
- A request is always created `pending`. The client cannot send or set a status. Only the partner confirms/declines (from `pending` only);
  the consumer may cancel a pending or confirmed request. A decided or cancelled request cannot be decided again (`409 invalid_state`).
- One live (pending or confirmed) request per offer slot: a partial unique index makes double booking impossible, also under concurrent
  submits (`409 slot_taken`; declined/cancelled requests free the slot). Slots are a grid of the offer's working hours in `Asia/Almaty`;
  busy and past slots are returned with `available=false`, never hidden. Booking window: now .. 60 days.
- Idempotency: the same key + same request replays the stored request (`200`), the same key with a different request is `422 idempotency_key_reused`.
  There is no automatic retry anywhere.
- Tenancy: the token carries no tenant (token contract). A business user's tenant is the partner linked to their `sub` in `partner_member`
  (created by `control`). Every partner query takes the partner id from that lookup, never from request input; another tenant's request is `404`.
  Partner views expose no consumer identity.
- Errors: `{code, message, correlationId, timestamp}` with stable codes; no addresses or other personal data in error bodies or logs.

## Data
`partner`, `partner_member`, `service_offer`, `booking_request` (Flyway `V2__home_services.sql`). The runtime role gets only
`SELECT, INSERT, UPDATE` on those four tables (`src/main/resources/ops/runtime-grants.sql`, tested in `MigrationRoleIsolationTest`);
no DELETE, no DDL, no Flyway history. The migration job runs with separate credentials (profile `migrate`).

## Run the tests
CI (`home-services.yml`) uses Testcontainers PostgreSQL 16. Without Docker, point the tests at a throw-away local PostgreSQL 16:
```
ZANGAR_TEST_DB_URL=jdbc:postgresql://localhost:5432/api ZANGAR_TEST_DB_USER=postgres ZANGAR_TEST_DB_PASSWORD=... ./gradlew test
# MigrationRoleIsolationTest additionally needs an empty dedicated database and roles svc_app/svc_migrator that do not exist:
ZANGAR_TEST_ISOLATION_DB_URL=jdbc:postgresql://localhost:5432/iso ...
```

## Not done (explicit)
- No Terraform/Render service/DEV deployment: the Neon project/role for `zangar_home_services` and a Render Free service need the owner's
  Terraform plan/apply approval (AGENTS.md). Until then the consumer app keeps `NotConnectedBackend`.
- `control` endpoints use audience `zangar-api` like the rest; ADR-008 asks for a separate `zangar-control-api` audience for the control API. Open.
- Offers have no edit/deactivate endpoint, no photo upload (the master photo is an `https` URL set by the partner), no payment, no reviews.
- Partner notification when a request arrives (push/SMS) does not exist; the partner polls `GET /api/v1/partner/booking-requests`.
- No image has been built or scanned locally (no Docker in the agent container); CI builds, smoke-tests and Trivy-scans it.

## Direction switch

`FEATURE_FLAGS_URL` points at the feature-flags service; `home_services.enabled` (ADR-023) closes new business only.
Scope and failure behaviour: `../../docs/beauty/RUNBOOKS.md`.
