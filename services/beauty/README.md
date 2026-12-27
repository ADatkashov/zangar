# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/` (`V1` baseline, `V2` Beauty core, `V3` appointments, `V4` reviews/completion, `V5` notification state, `V6` catalog media)

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

Implemented: seeded Beauty categories, authenticated catalog reads, Control partner creation, tenant-scoped salon services/specialists/weekly schedule, Pro me/availability, duration/buffer-aware slots, idempotent Consumer appointments, Business confirm/decline/assign/cancel/start/complete/no-show/reschedule, Pro accept/decline/start/complete, specialist time-off, appointment events, database exclusion constraints against overlapping specialist/consumer intervals, idempotent completion confirmation, moderated Consumer reviews (published-only moderation reads for Partner/Pro/Control), the Control appointment registry without consumer identity, derived Consumer/Business/Pro notification feeds with per-subject monotonic read markers, and private S3-compatible catalog media (presigned reserve→PUT→confirm for service galleries, specialist photos and partner logos; honest 503 when storage is not configured).

Not implemented yet: business onboarding, disputes/support threads, payments, and all Beauty UI.
Payment boundary — no checkout is enabled. Before adding it, implement ADR 013 in Beauty-owned tables and API. Price includes approved additions and discounts. Charge that price once, snapshot partner terms at intent creation, and reverse both shares on retained gross. Never read Home Services financial tables.
