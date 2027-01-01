package com.zangar.beauty.featureflags;

import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import java.time.Duration;
import java.net.Socket;
import java.net.ServerSocket;
import java.net.InetAddress;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;
import com.zangar.beauty.featureflags.infrastructure.HttpFeatureFlagProvider;

/** The HTTP provider fails closed on every doubt: blank URL, HTTP errors, unreachable platform, bad payloads. */
class HttpFeatureFlagProviderTest {
    private static final ObjectMapper JSON = new ObjectMapper();

    private HttpServer server(int status, String body, AtomicReference<String> seenAuthorization) throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/api/v1/feature-flags/beauty.partner_cabinet", exchange -> {
            if (seenAuthorization != null) {
                seenAuthorization.set(exchange.getRequestHeaders().getFirst("Authorization"));
            }
            byte[] payload = body.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, payload.length);
            exchange.getResponseBody().write(payload);
            exchange.close();
        });
        server.start();
        return server;
    }

    private String url(HttpServer server) {
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    @Test
    void enabledTruePassesThroughWithForwardedBearer() throws Exception {
        AtomicReference<String> auth = new AtomicReference<>();
        HttpServer server = server(200, "{\"key\":\"beauty.partner_cabinet\",\"enabled\":true}", auth);
        try {
            var provider = new HttpFeatureFlagProvider(url(server), JSON);
            assertThat(provider.isEnabled("beauty.partner_cabinet", "Bearer abc")).isTrue();
            assertThat(auth.get()).isEqualTo("Bearer abc");
        } finally {
            server.stop(0);
        }
    }

    @Test
    void enabledFalseStaysFalse() throws Exception {
        HttpServer server = server(200, "{\"key\":\"beauty.partner_cabinet\",\"enabled\":false}", null);
        try {
            var provider = new HttpFeatureFlagProvider(url(server), JSON);
            assertThat(provider.isEnabled("beauty.partner_cabinet", "Bearer abc")).isFalse();
        } finally {
            server.stop(0);
        }
    }

    @Test
    void httpErrorMalformedAndUnreachableAreDisabled() throws Exception {
        HttpServer broken = server(500, "{\"code\":\"internal_error\"}", null);
        HttpServer garbage = server(200, "not-json", null);
        try {
            assertThat(new HttpFeatureFlagProvider(url(broken), JSON).isEnabled("beauty.partner_cabinet", null)).isFalse();
            assertThat(new HttpFeatureFlagProvider(url(garbage), JSON).isEnabled("beauty.partner_cabinet", null)).isFalse();
        } finally {
            broken.stop(0);
            garbage.stop(0);
        }
        assertThat(new HttpFeatureFlagProvider("http://127.0.0.1:1", JSON).isEnabled("beauty.partner_cabinet", null)).isFalse();
        assertThat(new HttpFeatureFlagProvider("", JSON).isEnabled("beauty.partner_cabinet", null)).isFalse();
        assertThat(new HttpFeatureFlagProvider(null, JSON).isEnabled("beauty.partner_cabinet", null)).isFalse();
    }

    @Test
    void noAnswerIsUnknownAndTheNextRequestFindsTheWokenService() throws Exception {
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        AtomicInteger calls = new AtomicInteger();
        server.createContext("/api/v1/feature-flags/beauty.enabled", exchange -> {
            // The first answer is an error, as from a platform that is still starting.
            boolean first = calls.incrementAndGet() == 1;
            byte[] payload = "{\"enabled\":true}".getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(first ? 503 : 200, payload.length);
            exchange.getResponseBody().write(payload);
            exchange.close();
        });
        server.start();
        try {
            var provider = new HttpFeatureFlagProvider(url(server), JSON);
            assertThat(provider.state("beauty.enabled", null)).isEmpty();
            for (int i = 0; i < 100 && calls.get() < 2; i++) {
                Thread.sleep(20);
            }
            Thread.sleep(100);
            assertThat(provider.state("beauty.enabled", null)).contains(true);
        } finally {
            server.stop(0);
        }
        assertThat(new HttpFeatureFlagProvider("", JSON).state("beauty.enabled", null)).contains(false);
    }

    /** On a starved free instance the TLS handshake alone can take seconds; giving up there never wakes the sleeper. */
    @Test
    void aSlowHandshakeIsGivenTheRequestTimeout() throws Exception {
        try (ServerSocket slow = new ServerSocket(0, 1, InetAddress.getLoopbackAddress())) {
            Thread server = Thread.ofVirtual().start(() -> {
                try (Socket accepted = slow.accept()) {
                    Thread.sleep(2000);
                } catch (IOException | InterruptedException e) {
                    Thread.currentThread().interrupt();
                }
            });
            var provider = new HttpFeatureFlagProvider("https://127.0.0.1:" + slow.getLocalPort(), JSON);
            long started = System.nanoTime();
            assertThat(provider.isEnabled("beauty.partner_cabinet", "Bearer abc")).isFalse();
            assertThat(Duration.ofNanos(System.nanoTime() - started)).isGreaterThan(Duration.ofMillis(1800));
            server.join();
        }
    }
}
