package com.zangar.homeservices;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.featureflags.infrastructure.HttpDirectionSwitch;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.ObjectMapper;
import static org.assertj.core.api.Assertions.assertThat;

class HttpDirectionSwitchTest {
    private static HttpDirectionSwitch direction(String url, Duration ttl) {
        return new HttpDirectionSwitch(url, ttl, Clock.systemUTC(), new ObjectMapper());
    }

    @Test void staysOpenWithoutAnyAnswer() {
        assertThat(direction("", Duration.ZERO).isOpen()).isTrue();
        assertThat(direction("http://127.0.0.1:1", Duration.ZERO).isOpen()).isTrue();
    }

    @Test void followsExplicitAnswersAndKeepsTheLastOneThroughAnOutage() throws IOException {
        AtomicReference<String> body = new AtomicReference<>("{\"enabled\":false}");
        AtomicInteger calls = new AtomicInteger();
        AtomicReference<String> auth = new AtomicReference<>();
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/api/v1/feature-flags/home_services.enabled", exchange -> {
            calls.incrementAndGet();
            auth.set(exchange.getRequestHeaders().getFirst("Authorization"));
            byte[] bytes = body.get().getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        String url = "http://127.0.0.1:" + server.getAddress().getPort() + "/";
        HttpDirectionSwitch live = direction(url, Duration.ZERO);
        HttpDirectionSwitch cached = direction(url, Duration.ofHours(1));
        try {
            assertThat(live.isOpen()).isFalse();
            assertThat(auth.get()).isNull();
            body.set("garbage");
            assertThat(live.isOpen()).isFalse();
            body.set("{\"enabled\":true}");
            assertThat(live.isOpen()).isTrue();
            body.set("{\"enabled\":false}");
            assertThat(live.isOpen()).isFalse();
            assertThat(cached.isOpen()).isFalse();
            int before = calls.get();
            assertThat(cached.isOpen()).isFalse();
            assertThat(calls.get()).isEqualTo(before);
        } finally {
            server.stop(0);
        }
        assertThat(live.isOpen()).isFalse();
    }
}
