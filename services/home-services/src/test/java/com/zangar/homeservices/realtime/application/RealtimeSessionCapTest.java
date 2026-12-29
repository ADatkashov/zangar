package com.zangar.homeservices.realtime.application;

import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

/** Sockets that have not signed in get a small share of the capacity. */
class RealtimeSessionCapTest {
    @Test void anonymousSocketsCannotFillTheInstance() {
        var properties = new RealtimeProperties(10, 2, 8, Duration.ofSeconds(10), Duration.ofSeconds(10), Duration.ofHours(24), 500, List.of());
        var sessions = new RealtimeSessions(null, properties, new SimpleMeterRegistry(), Clock.systemUTC());
        assertThat(sessions.open("a", () -> {})).isTrue();
        assertThat(sessions.open("b", () -> {})).isTrue();
        assertThat(sessions.open("c", () -> {})).isFalse();
        sessions.remove("a");
        assertThat(sessions.open("c", () -> {})).isTrue();
    }
}
