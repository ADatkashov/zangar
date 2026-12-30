package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.metrics.RoutingMetrics;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.dbrouting.routing.ShardPools;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

/** The meters of a routed service, each driven by the condition it reports. */
class RoutingMetricsTest {
    private static final String KEY = "k".repeat(32);
    private final Cluster cluster = Cluster.get();
    private final SnapshotCodec codec = new SnapshotCodec(KEY);
    private final SimpleMeterRegistry meters = new SimpleMeterRegistry();
    @TempDir Path directory;

    private RegistrySnapshot home(UnaryOperator<RegistrySnapshot.PhysicalShard> change) {
        cluster.newRoute("home-1");
        cluster.newRoute("home-2");
        var home = SnapshotCodec.forDomain(new JdbcRegistrySource(cluster.platform).load(), "home");
        return new RegistrySnapshot(home.version(), home.shards().stream().map(change).toList(), home.routes(),
                Instant.now().plus(Duration.ofHours(1)));
    }

    private DomainRouting open(RegistrySnapshot snapshot) throws Exception {
        Path file = Files.writeString(directory.resolve("snapshot.json"), codec.encode(snapshot));
        return DomainRouting.open(new DomainRouting.Settings("home", file, KEY, Duration.ofMillis(50),
                Duration.ofMinutes(5), new ShardPools.Settings(Duration.ofSeconds(1), Duration.ofSeconds(5),
                Duration.ofSeconds(30)), null, "home-1"), Cluster.SECRETS, Clock.systemUTC());
    }

    private double gauge(String name, String... tags) {
        return meters.get(name).tags(tags).gauge().value();
    }

    private double failures(String shard, String reason) {
        return meters.get("zangar.routing.failures").tags("shard", shard, "reason", reason).counter().count();
    }

    private static RegistrySnapshot.PhysicalShard with(RegistrySnapshot.PhysicalShard s, String url, int poolSize) {
        return new RegistrySnapshot.PhysicalShard(s.id(), s.domain(), s.code(), url, s.usernameRef(), s.passwordRef(),
                poolSize, s.state());
    }

    @Test
    void reportsRegistryShardsSchemaAndPoolSaturation() throws Exception {
        try (DomainRouting routing = open(home(s -> with(s, s.jdbcUrl(), 1)));
             var metrics = new RoutingMetrics(routing, Clock.systemUTC())) {
            metrics.bindTo(meters);
            // Zero before anything happens, so that increase() sees the first failure.
            assertThat(failures("home-2", "shard_unreachable")).isZero();
            assertThat(failures("none", "registry_unavailable")).isZero();
            metrics.sample();
            for (String shard : List.of("home-1", "home-2")) {
                assertThat(gauge("zangar.routing.shard.up", "shard", shard)).isEqualTo(1);
                assertThat(gauge("zangar.db.schema.version", "shard", shard)).isPositive();
                assertThat(gauge("zangar.db.schema.failed", "shard", shard)).isZero();
            }
            assertThat(gauge("zangar.routing.registry.degraded")).isZero();
            assertThat(gauge("zangar.routing.registry.expires.seconds")).isBetween(3000d, 3600d);

            try (var binding = routing.bind("home-2"); Connection held = routing.dataSource().getConnection()) {
                assertThat(gauge("hikaricp.connections.active", "pool", "shard-home-2-main")).isEqualTo(1);
                assertThat(gauge("hikaricp.connections.max", "pool", "shard-home-2-main")).isEqualTo(1);
                assertThatThrownBy(() -> routing.dataSource().getConnection()).isInstanceOf(SQLException.class);
            }
            assertThat(failures("home-2", "pool_exhausted")).isEqualTo(1);
            assertThat(failures("home-2", "shard_unreachable")).isZero();

            assertThatThrownBy(() -> routing.shardOfCity(UUID.randomUUID()))
                    .isInstanceOf(RoutingException.Unroutable.class);
            assertThat(failures("none", "route_unroutable")).isEqualTo(1);
            assertThat(meters.getMeters()).allSatisfy(meter -> assertThat(meter.getId().getTags())
                    .allSatisfy(tag -> assertThat(tag.getValue()).matches("[a-z0-9_-]+")
                            .doesNotContainPattern("[0-9a-f]{8}-[0-9a-f]{4}")));

            Files.writeString(directory.resolve("snapshot.json"), "{}");
            Thread.sleep(150);
            routing.registry().snapshot();
            assertThat(gauge("zangar.routing.registry.degraded")).isEqualTo(1);
        }
    }

    @Test
    void reportsAShardThatDoesNotAnswer() throws Exception {
        var snapshot = home(s -> s.code().equals("home-2")
                ? with(s, "jdbc:postgresql://127.0.0.1:1/gone", 2) : s);
        try (DomainRouting routing = open(snapshot);
             var metrics = new RoutingMetrics(routing, Clock.systemUTC())) {
            metrics.bindTo(meters);
            metrics.sample();
            assertThat(gauge("zangar.routing.shard.up", "shard", "home-1")).isEqualTo(1);
            assertThat(gauge("zangar.routing.shard.up", "shard", "home-2")).isZero();
            assertThat(failures("home-2", "shard_unreachable")).isEqualTo(1);
            assertThat(gauge("zangar.db.schema.version", "shard", "home-2")).isNaN();
        }
    }
}
