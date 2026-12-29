package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.dbrouting.registry.SnapshotRegistrySource;
import com.zangar.dbrouting.routing.Access;
import com.zangar.dbrouting.routing.RouteKey;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class RegistrySourceTest {
    private static final SnapshotCodec CODEC = new SnapshotCodec("test-signing-key-" + UUID.randomUUID());
    private static Cluster cluster;

    @BeforeAll
    static void start() {
        cluster = Cluster.get();
    }

    private static RegistrySnapshot export(String domain) {
        return SnapshotCodec.forDomain(new JdbcRegistrySource(cluster.platform).load(), domain);
    }

    private static final class MutableClock extends Clock {
        private volatile Instant now = Instant.now();

        @Override public java.time.ZoneId getZone() { return ZoneOffset.UTC; }

        @Override public Clock withZone(java.time.ZoneId zone) { return this; }

        @Override public Instant instant() { return now; }

        void advance(Duration by) { now = now.plus(by); }
    }

    @Test
    void platformOutageServesCachedRoutesThenFailsClosed() {
        RouteKey key = cluster.newRoute("home-1");
        RouteKey uncached = cluster.newRoute("home-2");
        MutableClock clock = new MutableClock();
        var source = new JdbcRegistrySource(cluster.platform);
        try (var app = new Cluster.Instance(source, Duration.ofSeconds(10), Duration.ofMinutes(5), clock);
             var cold = new Cluster.Instance(source, Duration.ofSeconds(10), Duration.ofMinutes(5), clock)) {
            app.book(key, "up");
            Cluster.pause(cluster.platformContainer);
            try {
                clock.advance(Duration.ofSeconds(11));
                app.book(key, "during outage");
                assertThat(app.registry.degraded()).isTrue();
                app.router.resolve(uncached, Access.READ);
                assertThatThrownBy(() -> app.router.resolve(new RouteKey("home", UUID.randomUUID()), Access.READ))
                        .isInstanceOf(RoutingException.Unroutable.class);
                assertThatThrownBy(() -> cold.router.resolve(key, Access.READ))
                        .isInstanceOf(RoutingException.RegistryUnavailable.class);
                clock.advance(Duration.ofMinutes(6));
                assertThatThrownBy(() -> app.router.resolve(key, Access.READ))
                        .isInstanceOf(RoutingException.RegistryUnavailable.class);
            } finally {
                Cluster.unpause(cluster.platformContainer);
            }
            clock.advance(Duration.ofSeconds(11));
            app.book(key, "recovered");
            assertThat(app.registry.degraded()).isFalse();
        }
    }

    @Test
    void aHangingSourceDoesNotStallCachedTraffic() throws Exception {
        RouteKey key = cluster.newRoute("home-1");
        var entered = new java.util.concurrent.CountDownLatch(1);
        var release = new java.util.concurrent.CountDownLatch(1);
        var loads = new java.util.concurrent.atomic.AtomicInteger();
        RegistrySnapshot snapshot = export("home");
        MutableClock clock = new MutableClock();
        var registry = new CachedRegistry(() -> {
            if (loads.incrementAndGet() > 1) {
                entered.countDown();
                try {
                    release.await();
                } catch (InterruptedException e) {
                    throw new IllegalStateException(e);
                }
            }
            return snapshot;
        }, Duration.ofSeconds(1), Duration.ofHours(1), clock);
        registry.lookup("home", key.cityId());
        clock.advance(Duration.ofSeconds(2));
        try (var pool = java.util.concurrent.Executors.newFixedThreadPool(2)) {
            try {
                var slow = pool.submit(() -> registry.lookup("home", key.cityId()));
                assertThat(entered.await(5, java.util.concurrent.TimeUnit.SECONDS)).isTrue();
                var fast = pool.submit(() -> registry.lookup("home", key.cityId()));
                assertThat(fast.get(5, java.util.concurrent.TimeUnit.SECONDS).shard().code()).isEqualTo("home-1");
                pool.submit(registry::invalidate).get(5, java.util.concurrent.TimeUnit.SECONDS);
                release.countDown();
                slow.get(5, java.util.concurrent.TimeUnit.SECONDS);
            } finally {
                release.countDown();
            }
        }
        int before = loads.get();
        registry.lookup("home", key.cityId());
        assertThat(loads.get()).as("an invalidation during a refresh survives it").isEqualTo(before + 1);
    }

    @Test
    void stalenessIsMeasuredAfterTheFailedFetch() {
        RouteKey key = cluster.newRoute("home-1");
        RegistrySnapshot snapshot = export("home");
        MutableClock clock = new MutableClock();
        var down = new java.util.concurrent.atomic.AtomicBoolean();
        var registry = new CachedRegistry(() -> {
            if (down.get()) {
                clock.advance(Duration.ofMinutes(10));
                throw new IllegalStateException("timed out");
            }
            return snapshot;
        }, Duration.ofSeconds(1), Duration.ofMinutes(5), clock);
        registry.lookup("home", key.cityId());
        down.set(true);
        clock.advance(Duration.ofSeconds(2));
        assertThatThrownBy(() -> registry.lookup("home", key.cityId()))
                .isInstanceOf(RoutingException.RegistryUnavailable.class);
    }

    @Test
    void theStartupFallbackIsUsedOnceAndABadCopyIsReplaced(@TempDir Path dir) throws IOException {
        cluster.newRoute("home-1");
        String document = CODEC.encode(export("home"));
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/routes", exchange -> {
            byte[] bytes = document.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        URI uri = URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/routes");
        Path lastKnownGood = dir.resolve("lkg.json");
        try {
            Files.writeString(lastKnownGood, "not a snapshot");
            SnapshotRegistrySource.http(uri, Duration.ofSeconds(2), CODEC, lastKnownGood).load();
            assertThat(Files.readString(lastKnownGood)).isEqualTo(document);
        } finally {
            server.stop(0);
        }
        var restarted = SnapshotRegistrySource.http(uri, Duration.ofSeconds(2), CODEC, lastKnownGood);
        restarted.load();
        assertThatThrownBy(restarted::load).isInstanceOf(RuntimeException.class);
    }

    @Test
    void snapshotFileIsVerifiedDomainScopedAndNeverGoesBack(@TempDir Path dir) throws IOException {
        RouteKey key = cluster.newRoute("home-1");
        Path file = dir.resolve("routes.json");
        String old = CODEC.encode(export("home"));
        Files.writeString(file, old);
        MutableClock clock = new MutableClock();
        var registry = new CachedRegistry(SnapshotRegistrySource.file(file, CODEC), Duration.ofSeconds(1),
                Duration.ofHours(1), clock);
        assertThat(registry.lookup("home", key.cityId()).shard().code()).isEqualTo("home-1");
        assertThat(export("home").shards()).extracting(RegistrySnapshot.PhysicalShard::domain).containsOnly("home");
        assertThat(old).doesNotContain(Cluster.APP_PASSWORD, "beauty-1");

        cluster.newRoute("home-2");
        Files.writeString(file, CODEC.encode(export("home")));
        clock.advance(Duration.ofSeconds(2));
        registry.lookup("home", key.cityId());
        long current = registry.version().orElseThrow();

        for (String bad : new String[] {old, Files.readString(file).replace("home-1", "home-2"), "{}",
                new SnapshotCodec("x".repeat(32)).encode(export("home"))}) {
            Files.writeString(file, bad);
            clock.advance(Duration.ofSeconds(2));
            assertThat(registry.lookup("home", key.cityId()).shard().code()).isEqualTo("home-1");
            assertThat(registry.degraded()).isTrue();
            assertThat(registry.version()).hasValue(current);
        }
    }

    @Test
    void httpSnapshotSurvivesEndpointLossAndRestartAndTheFenceStopsItsStaleWrites(@TempDir Path dir)
            throws IOException {
        RouteKey key = cluster.newRoute("home-1");
        AtomicReference<String> body = new AtomicReference<>(CODEC.encode(export("home")));
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/routes", exchange -> {
            byte[] bytes = body.get().getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        URI uri = URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/routes");
        Path lastKnownGood = dir.resolve("lkg.json");
        try (var app = instance(uri, lastKnownGood)) {
            app.book(key, "a");
            server.stop(0);
            app.router.invalidate();
            app.book(key, "endpoint down");
            try (var restarted = instance(uri, lastKnownGood)) {
                restarted.book(key, "after restart");
            }
            try (var withoutCopy = instance(uri, dir.resolve("none.json"))) {
                assertThatThrownBy(() -> withoutCopy.book(key, "x"))
                        .isInstanceOf(RoutingException.RegistryUnavailable.class);
            }

            new CityMigrator(cluster.platform, cluster.connector).migrate(new CityMigrator.Request(
                    Cluster.HOME_PLAN, key.cityId(), cluster.shard("home-2").logicalId(), false, false));
            // The snapshot can never learn about the move; only the fence protects the data.
            assertThatThrownBy(() -> app.book(key, "stale")).isInstanceOf(RoutingException.StaleRoute.class);
            assertThatThrownBy(() -> app.executor.read(key, () -> 1)).isInstanceOf(RoutingException.StaleRoute.class);
            assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(3);
            assertThat(cluster.count("home-2", "booking", key.cityId())).isEqualTo(3);
        } finally {
            server.stop(0);
        }
    }

    private static Cluster.Instance instance(URI uri, Path lastKnownGood) {
        return new Cluster.Instance(SnapshotRegistrySource.http(uri, Duration.ofSeconds(2), CODEC, lastKnownGood),
                Duration.ofHours(1), Duration.ofHours(2), Clock.systemUTC());
    }
}
