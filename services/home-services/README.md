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

## Global data channel (ADR-025)

Everything is off by default. `ZANGAR_GLOBAL_ENABLED` turns the channel on (central audit); the parts that copy data to
platform-core have their own switches on top of it:

| Switch | What Home does |
|---|---|
| `ZANGAR_GLOBAL_IDENTITY_ENABLED` | sends profiles, addresses, operators, devices, delivery preferences, consents, notification settings and account deletion; applies the platform's withdrawals, message limits, quiet hours and erasures |
| `ZANGAR_GLOBAL_COMPANIES_ENABLED` | sends company profiles (partner and its members); copies the platform's companies |
| `ZANGAR_GLOBAL_CITIES_ENABLED` | copies the platform's cities and compares them with `city`; `city` stays the source |

platform-core needs its matching module. `ZANGAR_CORE_IDENTITY_ERASURE_DOMAINS` names the domains that must agree to a
deletion (default `home,beauty`): a domain listed there with its channel off keeps every deletion pending.

- A change is queued in its own transaction, in a savepoint: a queueing failure keeps the change and is counted
  (`zangar.global.forward.failed`). The next reconciliation sends it again.
- Backfill starts by itself when a switch is on, page by page, resuming from `global_backfill`. After it, a
  reconciliation runs every `ZANGAR_GLOBAL_RECONCILE_INTERVAL` (PT1H) on the primary shard and records counts and a
  checksum of the local rows per kind in `global_reconciliation`. Identity records and choices are compared by
  platform-core; company profiles are sent again and those missing from the published companies counted; cities are
  only counted.
- Marketing has three audiences (CLIENT, PRO, BUSINESS). Consents and delivery preferences are sent with their audience
  (delivery preference id `subject:audience`), history included, and a published withdrawal, limit or quiet window applies
  to that audience only. Push switched off on the platform for an app stops that app's marketing push. A pending deletion
  holds every audience. `mkt_audience_member` is not sent and nothing feeds it (separate decision).
- Restrictions (`global_restriction`) narrow consents, message limits, quiet hours and notification settings without
  rewriting the stored rows. Marketing waits until neither the window stored here (21:00 to 09:00 until the person
  chooses) nor the published one applies; the consent screen keeps showing the stored window. Allowing something again here removes the restriction on the primary shard; another shard drops it when
  the platform publishes the new state.
- While a deletion is pending (here or on the platform) no marketing is sent to the person.
- With identity on, Home purges its own data but does not disable the shared sign-in: it does so when the platform has
  erased the account, then confirms. A person with a business, specialist or operator role here is held, and the
  platform is told why. Until the platform decides, the person can still sign in.
- With identity off, account deletion behaves as before: **it disables the shared sign-in after checking only Home's own
  roles**, so a person who works in another domain only is locked out there too.

Resync (run against the shard concerned): read the streams again with
`UPDATE global_cursor SET position = 0, generation = generation + 1, recovering = true WHERE stream = 'identity-home';`,
send everything again with `DELETE FROM global_backfill;`, compare again with `DELETE FROM global_reconciliation;`.

After `platform_db` is restored, send completed erasures again from `global_erasure_log` (pseudonymous account ids
only): platform-core README, "Restore".

Rollback: switch the part off. Nothing more is queued, read or sent, and the domain tables were never replaced. What
stays: queued events (sent while the channel itself is on), withdrawals already received (they keep applying until the
person allows again), and deletions that were waiting for the platform (`global_erasure`): their data is purged but the
sign-in stays enabled until the switch is on again or an operator disables it.

Limits: consumed profiles, addresses and devices are not copied into Home (its own rows stay the source; a device that
moved to another account in another domain is not removed here); deletions completed before the switch are not reported
to the platform. An account with a specialist or business role is never erased automatically (see above), so its Pro and
Business marketing rows go only once the role is gone.

Local end-to-end run with Beauty and platform-core (Docker, openssl, Java 21):

    for s in platform-core home-services beauty; do (cd services/$s && ./gradlew bootJar); done
    python3 scripts/global-channel-e2e.py
