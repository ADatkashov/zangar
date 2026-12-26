package com.zangar.homeservices;

import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.containers.PostgreSQLContainer;

/** Shared PostgreSQL container for integration tests. */
abstract class IntegrationBase {
    /**
     * CI uses a Testcontainers PostgreSQL. A developer without Docker may point ZANGAR_TEST_DB_URL/USER/PASSWORD at a
     * throw-away local PostgreSQL 16 instead; tests only create uniquely named data and never drop anything.
     */
    static final String EXTERNAL_URL = System.getenv("ZANGAR_TEST_DB_URL");
    static final PostgreSQLContainer<?> POSTGRES = EXTERNAL_URL == null ? new PostgreSQLContainer<>("postgres:16") : null;
    static { if (POSTGRES != null) POSTGRES.start(); }

    static String dbUrl() { return POSTGRES != null ? POSTGRES.getJdbcUrl() : EXTERNAL_URL; }
    static String dbUser() { return POSTGRES != null ? POSTGRES.getUsername() : System.getenv("ZANGAR_TEST_DB_USER"); }
    static String dbPassword() { return POSTGRES != null ? POSTGRES.getPassword() : System.getenv("ZANGAR_TEST_DB_PASSWORD"); }

    static void props(DynamicPropertyRegistry r) {
        r.add("DB_URL", IntegrationBase::dbUrl);
        r.add("DB_USER", IntegrationBase::dbUser);
        r.add("DB_PASSWORD", IntegrationBase::dbPassword);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        // Many cached Spring contexts share one PostgreSQL (max_connections 100): idle pools must give their connections back.
        r.add("spring.datasource.hikari.minimum-idle", () -> "0");
        r.add("spring.datasource.hikari.idle-timeout", () -> "10000");
        // Home content is read back right after tests change it directly; the cache has its own test.
        r.add("zangar.home.cache-ttl", () -> "PT0S");
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", IntegrationBase::dbUrl);
        r.add("spring.flyway.user", IntegrationBase::dbUser);
        r.add("spring.flyway.password", IntegrationBase::dbPassword);
    }
}
