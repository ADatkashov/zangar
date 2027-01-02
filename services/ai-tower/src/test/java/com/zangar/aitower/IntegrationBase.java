package com.zangar.aitower;

import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * Real PostgreSQL. A container by default; AI_TOWER_TEST_DB_URL, _USER and _PASSWORD point at a disposable database where
 * Docker is not available.
 */
abstract class IntegrationBase {
    static final String OWNER_TOKEN = "test-owner-token-0123456789abcdef";
    private static PostgreSQLContainer<?> container;

    static void props(DynamicPropertyRegistry r) {
        String url = System.getenv("AI_TOWER_TEST_DB_URL");
        String user = System.getenv("AI_TOWER_TEST_DB_USER");
        String password = System.getenv("AI_TOWER_TEST_DB_PASSWORD");
        if (url == null) {
            container = container == null ? new PostgreSQLContainer<>("postgres:16") : container;
            container.start();
            url = container.getJdbcUrl();
            user = container.getUsername();
            password = container.getPassword();
        }
        String u = url;
        String n = user;
        String p = password;
        r.add("DB_URL", () -> u);
        r.add("DB_USER", () -> n);
        r.add("DB_PASSWORD", () -> p);
        r.add("AI_TOWER_OWNER_TOKEN", () -> OWNER_TOKEN);
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", () -> u);
        r.add("spring.flyway.user", () -> n);
        r.add("spring.flyway.password", () -> p);
        r.add("spring.flyway.clean-disabled", () -> "false");
    }
}
