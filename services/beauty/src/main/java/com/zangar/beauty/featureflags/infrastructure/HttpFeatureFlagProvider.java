package com.zangar.beauty.featureflags.infrastructure;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.CorrelationIdFilter;

/**
 * Calls the feature-flags platform service (ADR-023) with the caller's bearer token.
 * Fail closed: a blank base URL, any HTTP error, timeout or parse problem means "off".
 * Readiness never depends on the platform service; a sleeping free-tier instance simply
 * leaves gated surfaces disabled until it answers.
 */
@Service
public class HttpFeatureFlagProvider implements FeatureFlagProvider {
    private static final Logger log = LoggerFactory.getLogger(HttpFeatureFlagProvider.class);

    private final String baseUrl;
    private final ObjectMapper mapper;
    private final HttpClient client;

    public HttpFeatureFlagProvider(@Value("${zangar.feature-flags.url:}") String baseUrl, ObjectMapper mapper) {
        this.baseUrl = baseUrl == null ? "" : baseUrl.replaceAll("/+$", "");
        this.mapper = mapper;
        this.client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(1)).build();
    }

    @Override
    public boolean isEnabled(String key, String bearerToken) {
        if (baseUrl.isBlank()) {
            return false;
        }
        try {
            HttpRequest.Builder request = HttpRequest.newBuilder()
                    .uri(URI.create(baseUrl + "/api/v1/feature-flags/" + key))
                    .timeout(Duration.ofSeconds(3))
                    .GET();
            if (bearerToken != null && !bearerToken.isBlank()) {
                request.header("Authorization", bearerToken);
            }
            String correlationId = CorrelationIdFilter.current();
            if (correlationId != null) {
                request.header(CorrelationIdFilter.HEADER, correlationId);
            }
            HttpResponse<String> response = client.send(request.build(), HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                log.warn("feature flag evaluation unavailable key={} status={}", key, response.statusCode());
                return false;
            }
            JsonNode body = mapper.readTree(response.body());
            return body.hasNonNull("enabled") && body.get("enabled").asBoolean(false);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            log.warn("feature flag evaluation interrupted key={}", key);
            return false;
        } catch (Exception e) {
            log.warn("feature flag evaluation unavailable key={} error={}", key, e.getClass().getSimpleName());
            return false;
        }
    }
}
