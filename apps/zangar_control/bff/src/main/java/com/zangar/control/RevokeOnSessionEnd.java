package com.zangar.control;

import jakarta.servlet.http.HttpSessionEvent;
import jakarta.servlet.http.HttpSessionListener;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.function.Consumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.web.HttpSessionOAuth2AuthorizedClientRepository;
import org.springframework.stereotype.Component;

/**
 * Ends the Keycloak session when the web session ends, however it ends (sign-out, idle filter or container expiry).
 * Without this the refresh token held for the operator stays usable until the identity server's own idle timeout.
 * Best effort and off the request thread; nothing about the token is logged.
 */
@Profile("!setup")
@Component
class RevokeOnSessionEnd implements HttpSessionListener {
    /** Where {@link HttpSessionOAuth2AuthorizedClientRepository} keeps the tokens. */
    static final String CLIENTS = HttpSessionOAuth2AuthorizedClientRepository.class.getName() + ".AUTHORIZED_CLIENTS";
    private static final Logger LOG = LoggerFactory.getLogger(RevokeOnSessionEnd.class);
    private static final Duration TIMEOUT = Duration.ofSeconds(5);

    private final URI endSession;
    private final String secret;
    private final Consumer<Runnable> executor;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(TIMEOUT).build();

    @Autowired
    RevokeOnSessionEnd(@Value("${control.issuer}") String issuer, @Value("${control.secret}") String secret) {
        this(URI.create(issuer + "/protocol/openid-connect/logout"), secret, Thread.ofVirtual()::start);
    }

    RevokeOnSessionEnd(URI endSession, String secret, Consumer<Runnable> executor) {
        this.endSession = endSession;
        this.secret = secret;
        this.executor = executor;
    }

    @Override
    public void sessionDestroyed(HttpSessionEvent event) {
        if (!(event.getSession().getAttribute(CLIENTS) instanceof Map<?, ?> clients)) return;
        for (Object value : clients.values()) {
            if (value instanceof OAuth2AuthorizedClient client && client.getRefreshToken() != null) {
                String body = "client_id=" + encode(client.getClientRegistration().getClientId())
                        + "&client_secret=" + encode(secret)
                        + "&refresh_token=" + encode(client.getRefreshToken().getTokenValue());
                executor.accept(() -> send(body));
            }
        }
    }

    private void send(String body) {
        var request = HttpRequest.newBuilder(endSession).timeout(TIMEOUT)
                .header("Content-Type", "application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(body)).build();
        try {
            int status = http.send(request, HttpResponse.BodyHandlers.discarding()).statusCode();
            if (status >= 300) LOG.warn("identity session was not ended: status {}", status);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (java.io.IOException e) {
            LOG.warn("identity session was not ended: {}", e.getClass().getSimpleName());
        }
    }

    private static String encode(String value) { return URLEncoder.encode(value, StandardCharsets.UTF_8); }
}
