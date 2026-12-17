# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/` (`V1` baseline, `V2` Beauty core)

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

Implemented in the current slice: seeded Beauty categories, authenticated catalog reads, Control partner creation, tenant-scoped salon services/specialists/weekly schedule, and Pro me/availability with server-side tenant resolution.

Not implemented yet: business onboarding, appointments and slot interval protection, client bookings, photos/storage, reviews/disputes/support threads, notifications, and payments.