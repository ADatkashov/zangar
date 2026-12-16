# ZANGAR Beauty service

Independent Spring Boot business backend for the Beauty product.

- Approved topology: `beauty` / `zangar_beauty`
- Java 21, Spring Boot 4.2.0, Gradle 8.14
- Runtime never migrates the database
- JWT is validated locally against OIDC issuer/JWKS
- OpenAPI contract: `api/openapi.yaml`
- Schema: `src/main/resources/db/migration/V1__baseline.sql`

## Run tests

```powershell
./gradlew --no-daemon test bootJar
```

Docker/Testcontainers and a real PostgreSQL 16 are used by integration tests.

## Configuration

Supply DB and OIDC values through environment variables declared in `application.yml` and `application-migrate.yml`. Never commit secrets.

The current foundation exposes only authenticated `whoami` and control `admin/ping` endpoints. Beauty catalog, partners, services, appointments and tenant isolation are not implemented yet.