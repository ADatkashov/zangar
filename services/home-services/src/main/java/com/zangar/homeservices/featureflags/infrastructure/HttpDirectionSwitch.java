package com.zangar.homeservices.featureflags.infrastructure;

import com.zangar.homeservices.featureflags.application.DirectionSwitch;
import com.zangar.homeservices.web.CorrelationIdFilter;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicBoolean;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Asks the feature-flags platform service (ADR-023) without a token; the key is one of its anonymous ones.
 * Only an explicit answer closes the direction: Home Services is a live core service, so an unset URL or an outage
 * before the first answer leaves it open, and later outages keep the last answer (a switched-off stays off).
 * Answers and failed attempts are both reused for the cache TTL, and only one request at a time refreshes the answer
 * while the others keep the last one, so a sleeping instance delays one request per TTL.
 */
@Service
public class HttpDirectionSwitch implements DirectionSwitch {
    private static final Logger log = LoggerFactory.getLogger(HttpDirectionSwitch.class);
    private static final String PATH = "/api/v1/feature-flags/home_services.enabled";

    private final String baseUrl;
    private final Duration cacheTtl;
    private final Clock clock;
    private final ObjectMapper mapper;
    // The request timeout bounds connecting too; a shorter connect limit fails TLS handshakes on a starved instance.
    private final HttpClient client = HttpClient.newHttpClient();
    private volatile State state = new State(true, Instant.MIN);
    private final AtomicBoolean refreshing = new AtomicBoolean();

    private record State(boolean open, Instant validUntil) {}

    public HttpDirectionSwitch(@Value("${zangar.feature-flags.url:}") String baseUrl,
                               @Value("${zangar.feature-flags.cache-ttl:PT5S}") Duration cacheTtl,
                               Clock clock, ObjectMapper mapper) {
        this.baseUrl = baseUrl == null ? "" : baseUrl.replaceAll("/+$", "");
        this.cacheTtl = cacheTtl;
        this.clock = clock;
        this.mapper = mapper;
    }

    @Override
    public boolean isOpen() {
        State last = state;
        Instant now = clock.instant();
        if (baseUrl.isBlank() || now.isBefore(last.validUntil())) return last.open();
        // Before the first attempt there is no answer to fall back on: every request asks, so that a switched-off
        // direction does not open while another request is still waiting.
        if (last.validUntil().equals(Instant.MIN)) return refresh(last, now);
        if (!refreshing.compareAndSet(false, true)) return last.open();
        try {
            return refresh(last, now);
        } finally {
            refreshing.set(false);
        }
    }

    private boolean refresh(State last, Instant now) {
        boolean open = ask().orElse(last.open());
        state = new State(open, now.plus(cacheTtl));
        return open;
    }

    /** Empty when the platform service gave no usable answer. */
    private Optional<Boolean> ask() {
        try {
            HttpRequest.Builder request = HttpRequest.newBuilder()
                    .uri(URI.create(baseUrl + PATH))
                    .timeout(Duration.ofSeconds(3))
                    .GET();
            String correlationId = CorrelationIdFilter.current();
            if (correlationId != null) request.header(CorrelationIdFilter.HEADER, correlationId);
            HttpResponse<String> response = client.send(request.build(), HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                log.warn("direction flag unavailable status={}", response.statusCode());
                return Optional.empty();
            }
            JsonNode enabled = mapper.readTree(response.body()).get("enabled");
            return enabled != null && enabled.isBoolean() ? Optional.of(enabled.asBoolean()) : Optional.empty();
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        } catch (Exception e) {
            log.warn("direction flag unavailable error={}", e.getClass().getSimpleName());
            return Optional.empty();
        }
    }
}
