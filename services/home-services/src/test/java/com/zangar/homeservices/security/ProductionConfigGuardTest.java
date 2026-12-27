package com.zangar.homeservices.security;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.io.ClassPathResource;
import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** The prod profile refuses to start on DEV defaults and accepts a complete production configuration. */
class ProductionConfigGuardTest {
    private static final Map<String, Object> PROD = Map.of(
            "ZANGAR_API_DOCS_PUBLIC", "false",
            "OIDC_ISSUER", "https://id.example.test/realms/zangar",
            "OIDC_AUDIENCE", "zangar-api",
            "OIDC_JWK_SET_URI", "https://id.example.test/realms/zangar/protocol/openid-connect/certs",
            "OIDC_ALLOWED_CLIENTS", "zangar-client,zangar-pro",
            "ZANGAR_GEO_KUNDE_SEARCH_URL", "https://maps.example.test/search",
            "ZANGAR_GEO_KUNDE_ROUTING_URL", "https://maps.example.test/route");

    /** The real application.yml resolved against the given environment variables. */
    private static StandardEnvironment shipped(Map<String, Object> envVars) throws IOException {
        var env = new StandardEnvironment();
        env.getPropertySources().addFirst(new MapPropertySource("env", new HashMap<>(envVars)));
        var sources = new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yml"));
        sources.forEach(env.getPropertySources()::addLast);
        // Kunde URLs arrive as ZANGAR_GEO_KUNDE_*; Spring relaxed binding maps them, mirrored here explicitly.
        var kunde = new HashMap<String, Object>();
        if (envVars.containsKey("ZANGAR_GEO_KUNDE_SEARCH_URL")) kunde.put("zangar.geo.kunde-search-url", envVars.get("ZANGAR_GEO_KUNDE_SEARCH_URL"));
        if (envVars.containsKey("ZANGAR_GEO_KUNDE_ROUTING_URL")) kunde.put("zangar.geo.kunde-routing-url", envVars.get("ZANGAR_GEO_KUNDE_ROUTING_URL"));
        env.getPropertySources().addFirst(new MapPropertySource("kunde", kunde));
        return env;
    }

    @Test
    void shippedDevDefaultsAreRejectedWithEveryRelevantProblemNamed() throws IOException {
        var env = shipped(Map.of("OIDC_ISSUER", "http://localhost:8180/realms/x", "OIDC_AUDIENCE", "a",
                "OIDC_JWK_SET_URI", "http://localhost:8180/certs"));
        var problems = ProductionConfigGuard.violations(env::getProperty);
        String all = String.join("|", problems);
        assertTrue(all.contains("api-docs-public"), all);
        assertTrue(all.contains("zangar.security.issuer"), all);
        assertTrue(all.contains("zangar.security.jwk-set-uri"), all);
        assertTrue(all.contains("allowed-clients"), all);
        assertTrue(all.contains("Nominatim"), all);
        assertTrue(all.contains("OSRM"), all);
        assertThrows(IllegalStateException.class, () -> new ProductionConfigGuard(env));
    }

    @Test
    void completeProductionConfigurationStarts() throws IOException {
        var env = shipped(PROD);
        assertEquals(java.util.List.of(), ProductionConfigGuard.violations(env::getProperty));
        assertDoesNotThrow(() -> new ProductionConfigGuard(env));
    }

    @Test
    void mockPaymentsAndUnsignedWebhooksAreRejected() throws IOException {
        var vars = new HashMap<>(PROD);
        vars.put("ZANGAR_PAYMENTS_PROVIDER", "mock");
        assertTrue(String.join("|", ProductionConfigGuard.violations(shipped(vars)::getProperty)).contains("must not be mock"));
        vars.put("ZANGAR_PAYMENTS_PROVIDER", "somepsp");
        assertTrue(String.join("|", ProductionConfigGuard.violations(shipped(vars)::getProperty)).contains("webhook-secret"));
        vars.put("ZANGAR_PAYMENTS_WEBHOOK_SECRET", "x");
        assertTrue(ProductionConfigGuard.violations(shipped(vars)::getProperty).isEmpty());
    }

    @Test
    void publicDocsAndInsecureEndpointsAreRejected() {
        var props = new HashMap<>(Map.of(
                "zangar.security.api-docs-public", "true",
                "management.endpoints.web.exposure.include", "health,env"));
        String all = String.join("|", ProductionConfigGuard.violations(props::get));
        assertTrue(all.contains("api-docs-public"));
        assertTrue(all.contains("must not expose env"));
    }

    @Test
    void errorMessagesNeverContainConfiguredValues() throws IOException {
        var vars = new HashMap<>(PROD);
        vars.put("OIDC_ISSUER", "http://secret-host.internal.example/realms/z");
        String all = String.join("|", ProductionConfigGuard.violations(shipped(vars)::getProperty));
        assertFalse(all.contains("secret-host"), all);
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
