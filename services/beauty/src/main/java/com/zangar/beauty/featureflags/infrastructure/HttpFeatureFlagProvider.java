package com.zangar.beauty.featureflags.infrastructure;

import org.springframework.beans.factory.annotation.Autowired;
import java.time.Clock;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import com.zangar.beauty.featureflags.application.BeautyFlags;
import java.util.concurrent.ConcurrentHashMap;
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
 * Fail closed: a blank base URL, any HTTP error, timeout or parse problem keeps gated surfaces closed.
 * Readiness never depends on the platform service; a sleeping free-tier instance simply
 * leaves gated surfaces disabled until it answers.
 */
@Service
public class HttpFeatureFlagProvider implements FeatureFlagProvider {
    private static final Logger log = LoggerFactory.getLogger(HttpFeatureFlagProvider.class);

    private final String baseUrl;
    private final ObjectMapper mapper;
    private final HttpClient client;

    /** Flags are global; a successful answer is reused for this long. */
    private final Duration cacheTtl;
    /** How long a guest request (no token to forward) may rely on the last answer seen. */
    private final Duration guestMaxAge;
    private final Clock clock;
    private final Map<String, Answer> answers = new ConcurrentHashMap<>();

    /** Keys with a background wake-up in flight. */
    private final Set<String> waking = ConcurrentHashMap.newKeySet();
    /** A sleeping free-tier flag service needs well over a minute to answer its first request. */
    private static final Duration WAKE_TIMEOUT = Duration.ofMinutes(3);
    private static final Duration ASK_TIMEOUT = Duration.ofSeconds(3);

    private record Answer(boolean enabled, Instant at) {}

    /** Default cache settings. */
    public HttpFeatureFlagProvider(String baseUrl, ObjectMapper mapper) {
        this(baseUrl, Duration.ofSeconds(5), Duration.ofMinutes(5), Clock.systemUTC(), mapper);
    }

    @Autowired
    public HttpFeatureFlagProvider(@Value("${zangar.feature-flags.url:}") String baseUrl,
                                   @Value("${zangar.feature-flags.cache-ttl:PT5S}") Duration cacheTtl,
                                   @Value("${zangar.feature-flags.guest-max-age:PT5M}") Duration guestMaxAge,
                                   Clock clock, ObjectMapper mapper) {
        this.cacheTtl = cacheTtl;
        this.guestMaxAge = guestMaxAge;
        this.clock = clock;
        this.baseUrl = baseUrl == null ? "" : baseUrl.replaceAll("/+$", "");
        this.mapper = mapper;
        // The request timeout bounds connecting too. A shorter connect limit made the wake-up give up during the TLS handshake.
        this.client = HttpClient.newHttpClient();
    }

    @Override
    public boolean isEnabled(String key, String bearerToken) {
        return state(key, bearerToken).orElse(false);
    }

    @Override
    public Optional<Boolean> state(String key, String bearerToken) {
        if (baseUrl.isBlank()) {
            return Optional.of(false);
        }
        boolean guest = bearerToken == null || bearerToken.isBlank();
        Answer last = answers.get(key);
        Instant now = clock.instant();
        if (last != null && now.isBefore(last.at().plus(cacheTtl))) {
            return Optional.of(last.enabled());
        }
        Optional<Boolean> fresh = ask(key, bearerToken, ASK_TIMEOUT);
        if (fresh.isPresent()) {
            answers.put(key, new Answer(fresh.get(), now));
            return fresh;
        }
        // Only the direction switch is evaluated without a token: asking for it wakes the service for every key.
        wake(BeautyFlags.DIRECTION);
        return guest && last != null && now.isBefore(last.at().plus(guestMaxAge)) ? Optional.of(last.enabled()) : Optional.empty();
    }

    /** A first request after start would otherwise be the one that finds the flag service asleep. */
    @EventListener(ApplicationReadyEvent.class)
    void wakeOnStart() {
        if (!baseUrl.isBlank()) {
            wake(BeautyFlags.DIRECTION);
        }
    }

    /** Asks once in the background and waits long enough for a sleeping service; one request per key at a time. */
    private void wake(String key) {
        if (!waking.add(key)) {
            return;
        }
        Thread.ofVirtual().name("flag-wake").start(() -> {
            try {
                ask(key, null, WAKE_TIMEOUT).ifPresent(on -> answers.put(key, new Answer(on, clock.instant())));
            } finally {
                waking.remove(key);
            }
        });
    }

    /** Empty when the platform service gave no usable answer. */
    private Optional<Boolean> ask(String key, String bearerToken, Duration timeout) {
        try {
            HttpRequest.Builder request = HttpRequest.newBuilder()
                    .uri(URI.create(baseUrl + "/api/v1/feature-flags/" + key))
                    .timeout(timeout)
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
                return Optional.empty();
            }
            JsonNode body = mapper.readTree(response.body());
            return Optional.of(body.hasNonNull("enabled") && body.get("enabled").asBoolean(false));
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            log.warn("feature flag evaluation interrupted key={}", key);
            return Optional.empty();
        } catch (Exception e) {
            log.warn("feature flag evaluation unavailable key={} error={}", key, e.getClass().getSimpleName());
            return Optional.empty();
        }
    }
}
