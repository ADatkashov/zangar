# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/` (`V1` baseline, `V2` Beauty core, `V3` appointments, `V4` reviews/completion, `V5` notification state)

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

Implemented: seeded Beauty categories, authenticated catalog reads, Control partner creation, tenant-scoped salon services/specialists/weekly schedule, Pro me/availability, duration/buffer-aware slots, idempotent Consumer appointments, Business confirm/decline/assign/cancel/start/complete/no-show/reschedule, Pro accept/decline/start/complete, specialist time-off, appointment events, database exclusion constraints against overlapping specialist/consumer intervals, idempotent completion confirmation, moderated Consumer reviews (published-only moderation reads for Partner/Pro/Control), the Control appointment registry without consumer identity, and derived Consumer/Business/Pro notification feeds with per-subject monotonic read markers.

Not implemented yet: business onboarding, photos/storage, disputes/support threads, payments, and all Beauty UI.