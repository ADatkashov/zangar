package com.zangar.beauty.security;

import java.net.URI;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.function.Function;
import org.springframework.context.annotation.Profile;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

/**
 * Fail-closed startup check for the {@code prod} profile. The shipped defaults are DEV-friendly (public OpenAPI,
 * no OAuth client allow-list); a production deployment that forgets to override one of
 * them must not start. Messages name the property and the rule, never a value.
 */
@Component
@Profile("prod")
class ProductionConfigGuard {
    private static final Set<String> UNSAFE_ENDPOINTS = Set.of("*", "env", "heapdump", "threaddump", "beans", "mappings",
            "configprops", "loggers", "shutdown", "caches", "conditions", "scheduledtasks", "httpexchanges");

    ProductionConfigGuard(Environment env) {
        List<String> problems = violations(env::getProperty);
        if (!problems.isEmpty()) {
            throw new IllegalStateException("Refusing to start with the prod profile: " + String.join("; ", problems));
        }
    }

    static List<String> violations(Function<String, String> prop) {
        var problems = new ArrayList<String>();
        if (!"false".equalsIgnoreCase(blank(prop.apply("zangar.security.api-docs-public")))) {
            problems.add("zangar.security.api-docs-public must be false (OpenAPI schema must not be public)");
        }
        for (String name : new String[] {"zangar.security.issuer", "zangar.security.jwk-set-uri"}) {
            String value = blank(prop.apply(name));
            if (!isHttpsNonLocal(value)) problems.add(name + " must be an https URL on a non-local host");
        }
        String admin = blank(prop.apply("zangar.identity-roles.base-url"));
        if (!admin.isEmpty() && !isHttpsNonLocal(admin)) {
            problems.add("zangar.identity-roles.base-url must be an https URL on a non-local host");
        }
        // The DEV realm carries synthetic test numbers and DEV sign-in.
        if (blank(prop.apply("zangar.security.issuer")).replaceAll("/+$", "").endsWith("/realms/zangar-dev")) {
            problems.add("zangar.security.issuer must not be the DEV realm");
        }
        if (blank(prop.apply("zangar.security.allowed-clients")).isEmpty()) {
            problems.add("zangar.security.allowed-clients must list the permitted OAuth clients");
        }
        for (String endpoint : blank(prop.apply("management.endpoints.web.exposure.include")).split(",")) {
            if (UNSAFE_ENDPOINTS.contains(endpoint.strip().toLowerCase(Locale.ROOT))) {
                problems.add("management.endpoints.web.exposure.include must not expose " + endpoint.strip());
            }
        }
        return problems;
    }

    private static boolean isHttpsNonLocal(String url) {
        try {
            URI uri = URI.create(url);
            String host = uri.getHost() == null ? "" : uri.getHost().toLowerCase(Locale.ROOT);
            return "https".equalsIgnoreCase(uri.getScheme()) && !host.isEmpty()
                    && !host.equals("localhost") && !host.startsWith("127.") && !host.equals("::1") && !host.equals("[::1]");
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    private static String blank(String s) { return s == null ? "" : s.strip(); }
}
