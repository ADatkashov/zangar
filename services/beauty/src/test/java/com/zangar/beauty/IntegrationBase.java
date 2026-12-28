package com.zangar.beauty;

import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.containers.PostgreSQLContainer;

/** Shared PostgreSQL container for integration tests. Imports the enabled-by-default flag stub (ADR-023). */
@Import(TestFeatureFlags.class)
abstract class IntegrationBase {
    static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:16");
    static { POSTGRES.start(); }

    static void props(DynamicPropertyRegistry r) {
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl-1");
        r.add("DB_URL", POSTGRES::getJdbcUrl);
        r.add("DB_USER", POSTGRES::getUsername);
        r.add("DB_PASSWORD", POSTGRES::getPassword);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", POSTGRES::getJdbcUrl);
        r.add("spring.flyway.user", POSTGRES::getUsername);
        r.add("spring.flyway.password", POSTGRES::getPassword);
    }
}
