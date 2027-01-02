package com.zangar.beauty;

import org.springframework.test.context.TestPropertySource;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.containers.PostgreSQLContainer;

/** Shared PostgreSQL container for integration tests. Imports the enabled-by-default flag stub (ADR-023). */
// Shared API scenarios drive future visits to completion and book in quick succession; the booking windows,
// the expiry job and the rate limits have their own tests, which override these with dynamic properties.
@TestPropertySource(properties = {
        "zangar.booking.start-early-window=P90D", "zangar.booking.min-lead=PT0S",
        "zangar.booking.expiry.initial-delay=P1D", "zangar.rate-limit.public-reads-per-minute=0",
        "zangar.rate-limit.booking-writes-per-minute=0"})
@Import(TestFeatureFlags.class)
abstract class IntegrationBase {
    static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:17");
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
