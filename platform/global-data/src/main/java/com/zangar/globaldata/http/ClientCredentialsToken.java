package com.zangar.globaldata.http;

import com.zangar.globaldata.Json;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.function.Supplier;
import tools.jackson.databind.JsonNode;

/**
 * Access token of this service's own confidential Identity client (client credentials grant, platform/identity
 * README, "Service account"). Cached until shortly before expiry. The secret comes from the secret store.
 */
public final class ClientCredentialsToken implements Supplier<String> {
    private final HttpRequest request;
    private final HttpClient http;
    private String token;
    private Instant renewAt = Instant.EPOCH;

    public ClientCredentialsToken(URI tokenEndpoint, String clientId, String secret, Duration timeout) {
        this.http = HttpClient.newBuilder().connectTimeout(timeout).build();
        String form = "grant_type=client_credentials&client_id=" + encode(clientId) + "&client_secret="
                + encode(secret);
        this.request = HttpRequest.newBuilder(tokenEndpoint).timeout(timeout)
                .header("Content-Type", "application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(form)).build();
    }

    @Override
    public synchronized String get() {
        if (Instant.now().isBefore(renewAt)) {
            return token;
        }
        try {
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                throw new IOException("token endpoint answered " + response.statusCode());
            }
            JsonNode body = Json.MAPPER.readTree(response.body());
            token = body.required("access_token").asString();
            renewAt = Instant.now().plusSeconds(Math.max(body.required("expires_in").asLong() - 30, 0));
            return token;
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("interrupted while asking for a service token");
        }
    }

    private static String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }
}
