package com.zangar.beauty.security;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.io.ClassPathResource;

/** The prod profile refuses to start on DEV defaults and accepts a complete production configuration. */
class ProductionConfigGuardTest {
    private static final Map<String, Object> PROD = Map.of(
            "ZANGAR_API_DOCS_PUBLIC", "false",
            "OIDC_ISSUER", "https://id.example.test/realms/zangar",
            "OIDC_AUDIENCE", "zangar-beauty-api",
            "OIDC_JWK_SET_URI", "https://id.example.test/realms/zangar/protocol/openid-connect/certs",
            "OIDC_ALLOWED_CLIENTS", "zangar-client,zangar-pro");

    /** The real application.yml resolved against the given environment variables. */
    private static StandardEnvironment shipped(Map<String, Object> envVars) throws IOException {
        var env = new StandardEnvironment();
        env.getPropertySources().addFirst(new MapPropertySource("env", new HashMap<>(envVars)));
        new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yml"))
                .forEach(env.getPropertySources()::addLast);
        return env;
    }

    @Test
    void shippedDevDefaultsAreRejectedWithEveryRelevantProblemNamed() throws IOException {
        var env = shipped(Map.of("OIDC_ISSUER", "http://localhost:8180/realms/x", "OIDC_AUDIENCE", "a",
                "OIDC_JWK_SET_URI", "http://localhost:8180/certs"));
        String all = String.join("|", ProductionConfigGuard.violations(env::getProperty));
        assertTrue(all.contains("api-docs-public"), all);
        assertTrue(all.contains("zangar.security.issuer"), all);
        assertTrue(all.contains("zangar.security.jwk-set-uri"), all);
        assertTrue(all.contains("allowed-clients"), all);
        assertThrows(IllegalStateException.class, () -> new ProductionConfigGuard(env));
    }

    @Test
    void completeProductionConfigurationStarts() throws IOException {
        var env = shipped(PROD);
        assertEquals(java.util.List.of(), ProductionConfigGuard.violations(env::getProperty));
        assertDoesNotThrow(() -> new ProductionConfigGuard(env));
    }

    @Test
    void unsafeActuatorExposureIsRejected() {
        var props = new HashMap<>(Map.of("zangar.security.api-docs-public", "false",
                "management.endpoints.web.exposure.include", "health,env"));
        assertTrue(String.join("|", ProductionConfigGuard.violations(props::get)).contains("must not expose env"));
    }

    @Test
    void errorMessagesNeverContainConfiguredValues() throws IOException {
        var vars = new HashMap<>(PROD);
        vars.put("OIDC_ISSUER", "http://secret-host.internal.example/realms/z");
        assertFalse(String.join("|", ProductionConfigGuard.violations(shipped(vars)::getProperty)).contains("secret-host"));
    }

    @Test
    void theDevRealmIsRejected() {
        var props = new java.util.HashMap<String, String>();
        props.put("zangar.security.issuer", "https://id.example.test/realms/zangar-dev/");
        assertTrue(String.join("|", ProductionConfigGuard.violations(props::get)).contains("must not be the DEV realm"));
        props.put("zangar.security.issuer", "https://id.example.test/realms/zangar");
        assertFalse(String.join("|", ProductionConfigGuard.violations(props::get)).contains("DEV realm"));
    }
}
