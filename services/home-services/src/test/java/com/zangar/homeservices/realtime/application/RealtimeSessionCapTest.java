package com.zangar.homeservices.realtime.application;

import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

/** Sockets that have not signed in share a small pool; a new one pushes out the oldest. */
class RealtimeSessionCapTest {
    @Test void idleAnonymousSocketsCannotLockOthersOut() {
        var properties = new RealtimeProperties(10, 2, 8, Duration.ofSeconds(10), Duration.ofSeconds(10), Duration.ofHours(24), 500, List.of());
        var clock = new java.util.concurrent.atomic.AtomicReference<>(java.time.Instant.parse("2026-01-01T00:00:00Z"));
        var sessions = new RealtimeSessions(null, properties, new SimpleMeterRegistry(), new Clock() {
            @Override public java.time.ZoneId getZone() { return java.time.ZoneOffset.UTC; }
            @Override public Clock withZone(java.time.ZoneId zone) { return this; }
            @Override public java.time.Instant instant() { return clock.getAndUpdate(t -> t.plusSeconds(1)); }
        });
        var closed = new java.util.ArrayList<String>();
        for (String id : List.of("a", "b", "c", "d")) {
            assertThat(sessions.open(id, () -> closed.add(id))).isTrue();
        }
        assertThat(closed).containsExactly("a", "b");
    }
}
