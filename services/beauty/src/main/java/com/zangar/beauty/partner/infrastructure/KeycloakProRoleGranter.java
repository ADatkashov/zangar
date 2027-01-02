package com.zangar.beauty.partner.infrastructure;

import com.zangar.beauty.partner.domain.ProRoleGranter;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

/**
 * Keycloak Admin REST with the dedicated {@code zangar-beauty-roles} service account, whose fine-grained admin
 * permissions allow it to map only the {@code pro} realm role. It cannot read the role, so its id is configuration.
 * Disabled unless every setting is present. Responses, tokens and the secret are never logged.
 */
@Component
class KeycloakProRoleGranter implements ProRoleGranter {
    private static final Logger log = LoggerFactory.getLogger(KeycloakProRoleGranter.class);
    private static final String ROLE = "pro";
    private static final Duration TIMEOUT = Duration.ofSeconds(5);

    private final String baseUrl;
    private final String realm;
    private final String clientId;
    private final String clientSecret;
    private final String edgeSecret;
    private final String roleId;
    private final ObjectMapper json;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    KeycloakProRoleGranter(Environment env, ObjectMapper json) {
        this.baseUrl = setting(env, "base-url").replaceAll("/+$", "");
        this.realm = setting(env, "realm");
        this.clientId = setting(env, "client-id");
        this.clientSecret = setting(env, "client-secret");
        this.edgeSecret = setting(env, "edge-secret");
        this.roleId = setting(env, "pro-role-id");
        this.json = json;
    }

    private static String setting(Environment env, String name) {
        return env.getProperty("zangar.identity-roles." + name, "").strip();
    }

    @Override
    public boolean configured() {
        return !baseUrl.isEmpty() && !realm.isEmpty() && !clientId.isEmpty() && !clientSecret.isEmpty() && !roleId.isEmpty();
    }

    @Override
    public boolean grantPro(String userId) {
        if (!configured()) return false;
        try {
            var mapping = request("/admin/realms/" + enc(realm) + "/users/" + enc(userId) + "/role-mappings/realm")
                    .header("Authorization", "Bearer " + token())
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(
                            json.writeValueAsString(java.util.List.of(java.util.Map.of("id", roleId, "name", ROLE)))))
                    .build();
            int status = http.send(mapping, HttpResponse.BodyHandlers.discarding()).statusCode();
            if (status / 100 == 2) return true;
            log.warn("pro role assignment refused with HTTP {}", status);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (Exception e) {
            log.warn("pro role assignment failed: {}", e.getClass().getSimpleName());
        }
        return false;
    }

    private String token() throws Exception {
        String form = "grant_type=client_credentials&client_id=" + enc(clientId) + "&client_secret=" + enc(clientSecret);
        var call = request("/realms/" + enc(realm) + "/protocol/openid-connect/token")
                .header("Content-Type", "application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(form))
                .build();
        HttpResponse<String> response = http.send(call, HttpResponse.BodyHandlers.ofString());
        String token = response.statusCode() == 200
                ? json.readTree(response.body()).path("access_token").asString("") : "";
        if (token.isBlank()) throw new IllegalStateException("token request refused");
        return token;
    }

    private HttpRequest.Builder request(String path) {
        var builder = HttpRequest.newBuilder(URI.create(baseUrl + path)).timeout(TIMEOUT);
        if (!edgeSecret.isEmpty()) builder.header("X-Zangar-Edge-Secret", edgeSecret);
        return builder;
    }

    private static String enc(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8).replace("+", "%20");
    }
}
