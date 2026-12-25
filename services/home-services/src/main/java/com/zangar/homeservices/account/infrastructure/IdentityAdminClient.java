package com.zangar.homeservices.account.infrastructure;

import com.zangar.homeservices.web.ApiException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Narrow read/write access to the caller's own Keycloak sessions and credentials, through the Admin REST API
 * with a dedicated service-account client (client_credentials). The resource server still validates user JWTs
 * locally; this client is only used for the account-security screens, is disabled unless every setting is
 * present (503 {@code identity_admin_not_configured}), never retries blindly, and never leaks Keycloak error
 * bodies (502 {@code identity_admin_unavailable} instead). The admin plane additionally requires the edge
 * secret header (F5 guard).
 */
public interface IdentityAdminClient {
    record Session(String id, String ipAddress, Instant start, Instant lastAccess, List<String> clients) {}
    record Credential(String id, String type, String label, Instant createdAt) {}

    List<Session> sessions(String userId);
    void deleteSession(String userId, String sessionId);
    List<Credential> credentials(String userId);
    void deleteCredential(String userId, String credentialId);

    /**
     * The user's verified phone number (B13 invite acceptance), empty when the account has none
     * or it was never phone-verified. The 503/502 honesty contract of the other methods applies.
     */
    default java.util.Optional<String> verifiedPhone(String userId) {
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "identity_admin_not_configured", "Identity administration is not configured");
    }

    /** Disables the user so no new sign-in or token refresh succeeds. Idempotent. Same 503/502 contract. */
    default void disableUser(String userId) {
        throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "identity_admin_not_configured", "Identity administration is not configured");
    }
}

@Configuration
@EnableConfigurationProperties(IdentityAdminClientImpl.Settings.class)
class IdentityAdminConfig {
    @Bean
    IdentityAdminClient identityAdminClient(IdentityAdminClientImpl.Settings settings) {
        return new IdentityAdminClientImpl(settings, HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build(), JsonMapper.builder().build());
    }
}

class IdentityAdminClientImpl implements IdentityAdminClient {
    private static final Logger log = LoggerFactory.getLogger(IdentityAdminClientImpl.class);

    @org.springframework.boot.context.properties.ConfigurationProperties("zangar.identity-admin")
    record Settings(String baseUrl, String realm, String clientId, String clientSecret, String edgeSecret) {
        boolean configured() {
            return baseUrl != null && !baseUrl.isBlank() && realm != null && !realm.isBlank()
                    && clientId != null && !clientId.isBlank() && clientSecret != null && !clientSecret.isBlank()
                    && edgeSecret != null && !edgeSecret.isBlank();
        }
    }

    private final Settings settings;
    private final HttpClient http;
    private final JsonMapper json;
    private volatile String cachedToken;
    private volatile Instant tokenExpiresAt = Instant.EPOCH;

    IdentityAdminClientImpl(Settings settings, HttpClient http, JsonMapper json) {
        this.settings = settings;
        this.http = http;
        this.json = json;
    }

    boolean configured() {
        return settings.configured();
    }

    private ApiException notConfigured() {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "identity_admin_not_configured", "Identity administration is not configured");
    }

    private ApiException unavailable() {
        return new ApiException(HttpStatus.BAD_GATEWAY, "identity_admin_unavailable", "Identity administration is unavailable");
    }

    private synchronized String token() {
        Instant now = Instant.now();
        if (cachedToken != null && tokenExpiresAt.isAfter(now.plusSeconds(30))) return cachedToken;
        String form = "grant_type=client_credentials&client_id=" + enc(settings.clientId()) + "&client_secret=" + enc(settings.clientSecret());
        HttpRequest req = HttpRequest.newBuilder(URI.create(adminBase() + "/realms/" + enc(settings.realm()) + "/protocol/openid-connect/token"))
                .timeout(Duration.ofSeconds(10))
                .header("Content-Type", "application/x-www-form-urlencoded")
                .header("X-Zangar-Edge-Secret", settings.edgeSecret())
                .POST(HttpRequest.BodyPublishers.ofString(form))
                .build();
        JsonNode body = send(req);
        String token = body.path("access_token").asText(null);
        long expiresIn = body.path("expires_in").asLong(60);
        if (token == null || token.isBlank()) throw unavailable();
        cachedToken = token;
        tokenExpiresAt = now.plusSeconds(expiresIn);
        return token;
    }

    private String adminBase() {
        return settings.baseUrl().replaceAll("/+$", "");
    }

    private String userBase(String userId) {
        return adminBase() + "/admin/realms/" + enc(settings.realm()) + "/users/" + enc(userId);
    }

    private static String enc(String v) {
        return java.net.URLEncoder.encode(v, java.nio.charset.StandardCharsets.UTF_8).replace("+", "%20");
    }

    private JsonNode send(HttpRequest req) {
        try {
            HttpResponse<String> res = http.send(req, HttpResponse.BodyHandlers.ofString());
            if (res.statusCode() / 100 != 2) {
                log.warn("identity admin call failed with HTTP {}", res.statusCode());
                throw unavailable();
            }
            return res.body() == null || res.body().isBlank() ? json.readTree("{}") : json.readTree(res.body());
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("identity admin call error: {}", e.getClass().getSimpleName());
            throw unavailable();
        }
    }

    private HttpRequest.Builder authed(String url) {
        return HttpRequest.newBuilder(URI.create(url))
                .timeout(Duration.ofSeconds(10))
                .header("Authorization", "Bearer " + token())
                .header("X-Zangar-Edge-Secret", settings.edgeSecret());
    }

    private void requireConfigured() {
        if (!configured()) throw notConfigured();
    }

    @Override
    public List<Session> sessions(String userId) {
        requireConfigured();
        JsonNode arr = send(authed(userBase(userId) + "/sessions").GET().build());
        java.util.List<Session> out = new java.util.ArrayList<>();
        for (JsonNode s : arr) {
            List<String> clients = new java.util.ArrayList<>();
            JsonNode c = s.path("clients");
            if (c.isObject()) clients.addAll(new java.util.LinkedHashMap<>(json.convertValue(c, java.util.Map.class)).values());
            out.add(new Session(s.path("id").asText(), textOrNull(s, "ipAddress"), sessionInstant(s, "start"), sessionInstant(s, "lastAccess"), clients));
        }
        return out;
    }

    @Override
    public void deleteSession(String userId, String sessionId) {
        requireConfigured();
        send(authed(userBase(userId) + "/sessions/" + enc(sessionId)).DELETE().build());
    }

    @Override
    public List<Credential> credentials(String userId) {
        requireConfigured();
        JsonNode arr = send(authed(userBase(userId) + "/credentials").GET().build());
        java.util.List<Credential> out = new java.util.ArrayList<>();
        for (JsonNode cr : arr) {
            // Credential metadata only: credentialData (public keys, labels internals) never leaves the server.
            out.add(new Credential(cr.path("id").asText(), textOrNull(cr, "type"), textOrNull(cr, "userLabel"), instantOrNull(cr, "createdDate")));
        }
        return out;
    }

    @Override
    public void deleteCredential(String userId, String credentialId) {
        requireConfigured();
        send(authed(userBase(userId) + "/credentials/" + enc(credentialId)).DELETE().build());
    }

    @Override
    public java.util.Optional<String> verifiedPhone(String userId) {
        requireConfigured();
        JsonNode user = send(authed(userBase(userId)).GET().build());
        JsonNode attrs = user.path("attributes");
        JsonNode verified = attrs.path("phone_number_verified").get(0);
        JsonNode phone = attrs.path("phone_number").get(0);
        if (verified == null || !"true".equals(verified.asText(null)) || phone == null || phone.asText(null) == null
                || phone.asText().isBlank()) {
            return java.util.Optional.empty();
        }
        return java.util.Optional.of(phone.asText().strip());
    }

    @Override
    public void disableUser(String userId) {
        requireConfigured();
        // Read-modify-write: a partial representation could clear the user's attributes (the verified phone lives there).
        JsonNode user = send(authed(userBase(userId)).GET().build());
        if (!(user instanceof tools.jackson.databind.node.ObjectNode representation) || user.path("id").asText(null) == null) {
            throw unavailable();
        }
        representation.put("enabled", false);
        send(authed(userBase(userId)).header("Content-Type", "application/json")
                .PUT(HttpRequest.BodyPublishers.ofString(representation.toString())).build());
    }

    private static String textOrNull(JsonNode n, String field) {
        String v = n.path(field).asText(null);
        return v == null || v.isBlank() ? null : v;
    }

    private static Instant instantOrNull(JsonNode n, String field) {
        long epochMs = n.path(field).asLong(0);
        return epochMs <= 0 ? null : Instant.ofEpochMilli(epochMs);
    }

    /** Session start/lastAccess are epoch seconds in the Admin REST representation; credential dates are millis. */
    private static Instant sessionInstant(JsonNode n, String field) {
        long v = n.path(field).asLong(0);
        if (v <= 0) return null;
        return v < 100_000_000_000L ? Instant.ofEpochSecond(v) : Instant.ofEpochMilli(v);
    }
}
