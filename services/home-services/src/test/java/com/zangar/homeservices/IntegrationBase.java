package com.zangar.homeservices;

import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.containers.PostgreSQLContainer;

/** Shared PostgreSQL container for integration tests. */
abstract class IntegrationBase {
    /**
     * CI uses a Testcontainers PostgreSQL. A developer without Docker may point ZANGAR_TEST_DB_URL/USER/PASSWORD at a
     * throw-away local PostgreSQL 17 instead; tests only create uniquely named data and never drop anything.
     */
    static final String EXTERNAL_URL = System.getenv("ZANGAR_TEST_DB_URL");
    static final PostgreSQLContainer<?> POSTGRES = EXTERNAL_URL == null ? new PostgreSQLContainer<>("postgres:17") : null;
    static { if (POSTGRES != null) POSTGRES.start(); }

    static String dbUrl() { return POSTGRES != null ? POSTGRES.getJdbcUrl() : EXTERNAL_URL; }
    static String dbUser() { return POSTGRES != null ? POSTGRES.getUsername() : System.getenv("ZANGAR_TEST_DB_USER"); }
    static String dbPassword() { return POSTGRES != null ? POSTGRES.getPassword() : System.getenv("ZANGAR_TEST_DB_PASSWORD"); }

    /** A new empty database on the same server, for a test whose writes must not leak into the other tests. */
    static String isolatedDatabase(String prefix) {
        String name = prefix + "_" + java.util.UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        try (var connection = java.sql.DriverManager.getConnection(dbUrl(), dbUser(), dbPassword());
             var statement = connection.createStatement()) {
            statement.execute("CREATE DATABASE " + name);
        } catch (java.sql.SQLException e) {
            throw new IllegalStateException("Cannot create the test database", e);
        }
        return dbUrl().replaceFirst("(//[^/]+/)[^?]+", "$1" + name);
    }

    /** A directory entry for a city a test keeps to itself: a service can only be created in a known, active city. */
    static void ensureCity(String slug) {
        try (var connection = java.sql.DriverManager.getConnection(dbUrl(), dbUser(), dbPassword());
             var insert = connection.prepareStatement(
                     "INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (?, ?, ?, ?) ON CONFLICT (slug) DO NOTHING")) {
            for (int i = 1; i <= 4; i++) insert.setString(i, slug);
            insert.executeUpdate();
        } catch (java.sql.SQLException e) {
            throw new IllegalStateException("Cannot create the test city", e);
        }
    }

    /** Promo codes are off until an operator turns them on; ZANGAR money is a second flag, off unless a test needs it. */
    static void promoFlags(org.springframework.jdbc.core.simple.JdbcClient jdbc, boolean zangarFunding) {
        jdbc.sql("UPDATE mkt_feature_flag SET enabled = true WHERE flag_key = 'marketing.promo_codes'").update();
        jdbc.sql("UPDATE mkt_feature_flag SET enabled = :on WHERE flag_key = 'marketing.platform_funding'").param("on", zangarFunding).update();
    }

    static void props(DynamicPropertyRegistry r) {
        r.add("DB_URL", IntegrationBase::dbUrl);
        // BookingApiTest.control() signs in as "ctl": the operator every flow test uses, with every permission (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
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
