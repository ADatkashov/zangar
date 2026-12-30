package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.domain.ShardInfrastructure;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.ShardPools;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.SQLException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

/** What a domain service accepts as its only shard. */
class DomainRoutingTest {
    private static final String KEY = "k".repeat(32);
    private final Cluster cluster = Cluster.get();
    private final SnapshotCodec codec = new SnapshotCodec(KEY);
    @TempDir Path directory;

    /** Home routes of shard home-1 only: what an export looks like while the domain has one shard. */
    private RegistrySnapshot oneShard() {
        cluster.newRoute("home-1");
        var home = SnapshotCodec.forDomain(new JdbcRegistrySource(cluster.platform).load(), "home");
        var shard = home.shards().stream().filter(s -> s.code().equals("home-1")).toList();
        return new RegistrySnapshot(home.version(), shard,
                home.routes().stream().filter(r -> r.physicalShardId().equals(shard.getFirst().id())).toList(),
                Instant.now().plus(Duration.ofHours(1)));
    }

    private DomainRouting open(String document, String domain) throws IOException {
        Path file = Files.writeString(directory.resolve("snapshot.json"), document);
        return DomainRouting.open(new DomainRouting.Settings(domain, file, KEY, Duration.ofMillis(100),
                Duration.ZERO, ShardPools.Settings.defaults()), Cluster.SECRETS, Clock.systemUTC());
    }

    @Test
    void refusesEverySnapshotItCannotTrust() {
        RegistrySnapshot good = oneShard();
        var both = new JdbcRegistrySource(cluster.platform).load();
        List<String> refused = List.of(
                new SnapshotCodec("z".repeat(32)).encode(good),
                "{}",
                codec.encode(good.expiringAt(null)),
                codec.encode(good.expiringAt(Instant.now().minusSeconds(1))),
                codec.encode(SnapshotCodec.forDomain(both, "home").expiringAt(good.expiresAt())),
                codec.encode(SnapshotCodec.forDomain(both, "beauty").expiringAt(good.expiresAt())));
        for (String document : refused) {
            assertThatThrownBy(() -> open(document, "home")).isInstanceOf(RuntimeException.class);
        }
        assertThatThrownBy(() -> DomainRouting.open(new DomainRouting.Settings("home", null, KEY,
                Duration.ofSeconds(1), Duration.ZERO, ShardPools.Settings.defaults()), Cluster.SECRETS,
                Clock.systemUTC())).isInstanceOf(RoutingException.class);
    }

    @Test
    void servesOnlyADatabaseThatIsItsOwnDomainsShard() throws Exception {
        RegistrySnapshot good = oneShard();
        try (DomainRouting routing = open(codec.encode(good), "home");
             var connection = routing.dataSource().getConnection()) {
            assertThat(connection.isValid(1)).isTrue();
        }
        // The same snapshot pointed at a beauty database: the database itself disagrees.
        var shard = good.shards().getFirst();
        var beauty = cluster.shard("beauty-1").container();
        var wrong = new RegistrySnapshot(good.version(), List.of(new RegistrySnapshot.PhysicalShard(shard.id(), "home",
                shard.code(), "jdbc:postgresql://" + beauty.getHost() + ":" + beauty.getMappedPort(5432) + "/"
                + beauty.getDatabaseName(), shard.usernameRef(), shard.passwordRef(), 2, shard.state())),
                good.routes(), good.expiresAt());
        try (DomainRouting routing = open(codec.encode(wrong), "home")) {
            assertThatThrownBy(() -> routing.dataSource().getConnection()).isInstanceOf(SQLException.class)
                    .hasMessageContaining("does not belong");
        }
    }

    @Test
    void withAPrimaryShardServesEveryShardAndNoneByDefault() throws Exception {
        cluster.newRoute("home-1");
        RouteKey moved = cluster.newRoute("home-2");
        var all = SnapshotCodec.forDomain(new JdbcRegistrySource(cluster.platform).load(), "home")
                .expiringAt(Instant.now().plus(Duration.ofHours(1)));
        Path file = Files.writeString(directory.resolve("snapshot.json"), codec.encode(all));
        var settings = new DomainRouting.Settings("home", file, KEY, Duration.ofMillis(100), Duration.ZERO,
                ShardPools.Settings.defaults(), null, "home-1");
        try (DomainRouting routing = DomainRouting.open(settings, Cluster.SECRETS, Clock.systemUTC())) {
            assertThat(routing.sharded()).isTrue();
            assertThat(routing.shardCodes()).containsExactly("home-1", "home-2");
            assertThat(routing.shardOfCity(moved.cityId())).isEqualTo("home-2");
            assertThatThrownBy(() -> routing.dataSource().getConnection()).isInstanceOf(SQLException.class);
            try (var binding = routing.bind("home-2"); var connection = routing.dataSource().getConnection()) {
                assertThat(routing.boundShard()).contains("home-2");
                assertThat(routing.citiesOutside("home-2")).doesNotContain(moved.cityId());
                assertThat(routing.citiesOutside("home-1")).contains(moved.cityId());
                assertThat(connection.getMetaData().getURL())
                        .contains(":" + cluster.shard("home-2").container().getMappedPort(5432) + "/");
            }
            assertThat(routing.boundShard()).isEmpty();
            try (var foreign = routing.bind("beauty-1")) {
                assertThatThrownBy(() -> routing.dataSource().getConnection()).isInstanceOf(Exception.class);
            }
        }
        assertThatThrownBy(() -> DomainRouting.open(new DomainRouting.Settings("home", file, KEY,
                Duration.ofMillis(100), Duration.ZERO, ShardPools.Settings.defaults(), "home-1", "home-1"),
                Cluster.SECRETS, Clock.systemUTC())).isInstanceOf(RoutingException.class);
    }

    @Test
    void aCityWriteNeedsATransactionAndInstallingAShardIsRepeatable() throws Exception {
        try (DomainRouting routing = open(codec.encode(oneShard()), "home")) {
            assertThatThrownBy(() -> routing.requireWritableCity("nowhere"))
                    .isInstanceOf(RoutingException.RouteContextViolation.class);
        }
        ShardInfrastructure.install(cluster.shard("home-1").admin(), "home");
        assertThatThrownBy(() -> ShardInfrastructure.install(cluster.shard("home-1").admin(), "beauty"))
                .isInstanceOf(IllegalStateException.class);
    }
}
