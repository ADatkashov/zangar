package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.admin.ShardFence;
import com.zangar.dbrouting.registry.RegistrySnapshot.PhysicalShard;
import com.zangar.dbrouting.registry.ShardState;
import com.zangar.dbrouting.routing.Access;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.ShardPools;
import java.sql.SQLException;
import java.time.Clock;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;

class RoutingTest {
    private static Cluster cluster;
    private static Cluster.Instance app;

    @BeforeAll
    static void start() {
        cluster = Cluster.get();
        app = cluster.instance();
    }

    @AfterAll
    static void stop() {
        app.close();
    }

    @Test
    void domainThenCitySelectExactlyOneServer() {
        UUID city = cluster.newCity();
        cluster.admin.assignRoute("home", city, cluster.shard("home-2").logicalId());
        cluster.admin.assignRoute("beauty", city, cluster.shard("beauty-1").logicalId());

        app.book(new RouteKey("home", city), "home");
        RouteKey beauty = new RouteKey("beauty", city);
        app.executor.write(beauty, () -> app.jdbc.update("INSERT INTO appointment VALUES (?, ?, 'b')",
                UUID.randomUUID(), city));

        assertThat(cluster.count("home-2", "booking", city)).isOne();
        assertThat(cluster.count("home-1", "booking", city)).isZero();
        assertThat(cluster.count("beauty-1", "appointment", city)).isOne();
        assertThat(cluster.count("beauty-2", "appointment", city)).isZero();
        assertThat(cluster.shard("beauty-1").sql().queryForObject("SELECT to_regclass('booking') IS NULL",
                Boolean.class)).isTrue();
    }

    @Test
    void unroutableKeysFailWithoutAnyFallback() {
        RouteKey homeOnly = cluster.newRoute("home-1");
        assertThatThrownBy(() -> app.router.resolve(new RouteKey("beauty", homeOnly.cityId()), Access.READ))
                .isInstanceOf(RoutingException.Unroutable.class);
        assertThatThrownBy(() -> app.router.resolve(new RouteKey("home", UUID.randomUUID()), Access.WRITE))
                .isInstanceOf(RoutingException.Unroutable.class);
        assertThatThrownBy(() -> app.router.resolve(new RouteKey("taxi", homeOnly.cityId()), Access.READ))
                .isInstanceOf(RoutingException.Unroutable.class);
    }

    @Test
    void shardOutageIsIsolated() {
        RouteKey healthy = cluster.newRoute("home-1");
        RouteKey broken = cluster.newRoute("home-2");
        RouteKey beauty = cluster.newRoute("beauty-1");
        app.book(broken, "before");
        app.router.resolve(healthy, Access.READ);
        Cluster.pause(cluster.shard("home-2").container());
        try {
            assertThatThrownBy(() -> app.book(broken, "during")).hasStackTraceContaining("home-2");
            app.book(healthy, "during");
            app.executor.read(beauty, () -> app.jdbc.queryForObject("SELECT count(*) FROM appointment", Long.class));
            assertThat(app.pools.healthy(app.router.resolve(healthy, Access.READ).shard())).isTrue();
            assertThat(app.pools.healthy(app.router.resolve(broken, Access.READ).shard())).isFalse();
            assertThatThrownBy(() -> app.book(broken, "cooling")).hasStackTraceContaining("cooling down");
        } finally {
            Cluster.unpause(cluster.shard("home-2").container());
        }
        assertThat(app.pools.healthy(app.router.resolve(broken, Access.READ).shard())).isTrue();
        app.book(broken, "after");
        assertThat(cluster.count("home-1", "booking", broken.cityId())).isZero();
    }

    @Test
    void staleVersionIsRejectedByTheShardThenRefreshed() {
        RouteKey key = cluster.newRoute("home-1");
        app.book(key, "v1");
        cluster.admin.setRouteState(key.domain(), key.cityId(), ShardState.READ_ONLY);

        // The cache still says ACTIVE v1; only the shard knows better.
        assertThatThrownBy(() -> app.book(key, "stale")).isInstanceOf(RoutingException.StaleRoute.class);
        assertThatThrownBy(() -> app.book(key, "refreshed")).isInstanceOf(RoutingException.NotAvailable.class);
        app.executor.read(key, () -> app.jdbc.queryForObject("SELECT count(*) FROM booking", Long.class));

        cluster.admin.setRouteState(key.domain(), key.cityId(), ShardState.ACTIVE);
        app.router.invalidate();
        app.book(key, "v3");
        assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(2);
    }

    @Test
    void definerFunctionsResolveTemporaryObjectsLast() {
        var paths = cluster.shard("home-1").sql().queryForList(
                "SELECT array_to_string(proconfig, ';') FROM pg_proc WHERE prosecdef AND proname LIKE 'zr_%'", String.class);
        assertThat(paths).hasSize(2).allSatisfy(path -> assertThat(path).startsWith("search_path=pg_catalog, ")
                .endsWith(", pg_temp"));
    }

    @Test
    void shardStateFencesEveryCityOnTheShard() {
        RouteKey key = cluster.newRoute("beauty-2");
        Runnable write = () -> app.executor.write(key, () -> app.jdbc.update(
                "INSERT INTO appointment VALUES (?, ?, 'x')", UUID.randomUUID(), key.cityId()));
        write.run();
        UUID shard = cluster.shard("beauty-2").physicalId();
        cluster.admin.setShardState(shard, ShardState.MAINTENANCE);
        try {
            assertThatThrownBy(write::run).isInstanceOf(RoutingException.StaleRoute.class);
            assertThatThrownBy(write::run).isInstanceOf(RoutingException.NotAvailable.class);
            assertThatThrownBy(() -> cluster.newRoute("beauty-2")).isInstanceOf(RoutingException.class);
        } finally {
            cluster.admin.setShardState(shard, ShardState.ACTIVE);
        }
        app.router.invalidate();
        write.run();
    }

    @Test
    void aFailedReopenLeavesCachedRoutesRejected() {
        RouteKey key = cluster.newRoute("beauty-2");
        UUID shard = cluster.shard("beauty-2").physicalId();
        try (var cached = cluster.instance()) {
            Runnable write = () -> cached.executor.write(key, () -> cached.jdbc.update(
                    "INSERT INTO appointment VALUES (?, ?, 'x')", UUID.randomUUID(), key.cityId()));
            write.run();
            cluster.admin.setShardState(shard, ShardState.MAINTENANCE);
            var sql = cluster.platformSql;
            sql.execute("CREATE FUNCTION test_fail_commit() RETURNS trigger LANGUAGE plpgsql AS "
                    + "$$ BEGIN RAISE EXCEPTION 'commit lost'; END $$");
            sql.execute("CREATE CONSTRAINT TRIGGER test_fail AFTER UPDATE ON physical_shard DEFERRABLE INITIALLY "
                    + "DEFERRED FOR EACH ROW EXECUTE FUNCTION test_fail_commit()");
            try {
                assertThatThrownBy(() -> cluster.admin.setShardState(shard, ShardState.ACTIVE))
                        .hasStackTraceContaining("commit lost");
                assertThatThrownBy(write::run).isInstanceOf(RoutingException.StaleRoute.class);
            } finally {
                sql.execute("DROP TRIGGER test_fail ON physical_shard");
                sql.execute("DROP FUNCTION test_fail_commit()");
                // Closing again must work although the shard fence is ahead of the platform.
                cluster.admin.setShardState(shard, ShardState.MAINTENANCE);
                cluster.admin.setShardState(shard, ShardState.ACTIVE);
            }
        }
    }

    @Test
    void anUnreachableShardCanOnlyBeMarkedUnavailable() {
        RouteKey key = cluster.newRoute("beauty-2");
        UUID shard = cluster.shard("beauty-2").physicalId();
        String state = "SELECT state FROM physical_shard WHERE id = ?";
        Cluster.pause(cluster.shard("beauty-2").container());
        try {
            assertThatThrownBy(() -> cluster.admin.setShardState(shard, ShardState.MAINTENANCE))
                    .isInstanceOf(DataAccessException.class);
            assertThat(cluster.platformSql.queryForObject(state, String.class, shard)).isEqualTo("ACTIVE");
            assertThat(cluster.admin.setShardState(shard, ShardState.UNAVAILABLE)).isFalse();
            assertThat(cluster.platformSql.queryForObject(state, String.class, shard)).isEqualTo("UNAVAILABLE");
        } finally {
            Cluster.unpause(cluster.shard("beauty-2").container());
        }
        try {
            assertThat(cluster.admin.setShardState(shard, ShardState.UNAVAILABLE)).isTrue();
            assertThat(cluster.shard("beauty-2").sql().queryForObject(
                    "SELECT state FROM route_fence WHERE city_id = ?", String.class, key.cityId()))
                    .isEqualTo("FENCED");
        } finally {
            cluster.admin.setShardState(shard, ShardState.ACTIVE);
        }
    }

    @Test
    void replacingAPoolKeepsBorrowedConnectionsAndSurvivesAFailedBuild() throws SQLException {
        var shard = app.router.resolve(cluster.newRoute("home-1"), Access.READ).shard();
        try (var pools = new ShardPools(Cluster.SECRETS, ShardPools.Settings.defaults(), Clock.systemUTC());
             var borrowed = pools.connection(shard)) {
            var resized = copy(shard, shard.passwordRef(), shard.poolMaxSize() + 1);
            try (var next = pools.connection(resized)) {
                assertThat(next.isValid(2)).isTrue();
            }
            assertThat(borrowed.isValid(2)).isTrue();
            assertThatThrownBy(() -> pools.connection(copy(shard, "env:MISSING", shard.poolMaxSize())))
                    .isInstanceOf(RuntimeException.class);
            try (var after = pools.connection(resized)) {
                assertThat(after.isValid(2)).isTrue();
            }
        }
    }

    private static PhysicalShard copy(PhysicalShard shard, String passwordRef, int poolMaxSize) {
        return new PhysicalShard(shard.id(), shard.domain(), shard.code(), shard.jdbcUrl(), shard.usernameRef(),
                passwordRef, poolMaxSize, shard.state());
    }

    @Test
    void rollbackNeverHoldsTheFenceRowWhileWaitingForWriters() throws Exception {
        RouteKey key = cluster.newRoute("home-1");
        var shard = cluster.shard("home-1");
        try (var writer = shard.admin().getConnection(); var executor = Executors.newSingleThreadExecutor()) {
            writer.setAutoCommit(false);
            String where = "'" + key.domain() + "', '" + key.cityId() + "'";
            writer.createStatement().execute("SELECT pg_advisory_xact_lock_shared(zr_fence_key(" + where + "))");
            var abandon = executor.submit(() -> ShardFence.abandon(shard.admin(), key.domain(), key.cityId(), 2));
            String waiting = "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND NOT granted";
            long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(30);
            while (shard.sql().queryForObject(waiting, Integer.class) == 0) {
                assertThat(System.nanoTime()).isLessThan(deadline);
                Thread.sleep(10);
            }
            writer.createStatement().execute("SELECT 1 FROM route_fence WHERE city_id = '" + key.cityId()
                    + "' FOR SHARE");
            writer.commit();
            abandon.get(10, TimeUnit.SECONDS);
        }
    }

    @Test
    void theShardRejectsUnroutedAndForeignWrites() {
        RouteKey key = cluster.newRoute("home-1");
        RouteKey other = cluster.newRoute("home-1");
        var direct = cluster.shard("home-1").sql();
        assertThatThrownBy(() -> direct.update("INSERT INTO booking (id, city_id, note) VALUES (?, ?, 'raw')",
                UUID.randomUUID(), key.cityId())).isInstanceOf(DataAccessException.class)
                .hasStackTraceContaining("write rejected");
        assertThatThrownBy(() -> app.executor.write(key, () -> app.jdbc.update(
                "INSERT INTO booking (id, city_id, note) VALUES (?, ?, 'foreign')", UUID.randomUUID(),
                other.cityId()))).isInstanceOf(RoutingException.StaleRoute.class);
        assertThatThrownBy(() -> app.executor.write(key, () -> app.jdbc.update("UPDATE route_fence SET state = 'OPEN'")))
                .hasStackTraceContaining("permission denied");
        assertThatThrownBy(() -> direct.execute("TRUNCATE booking CASCADE")).hasStackTraceContaining("TRUNCATE");
    }

    @Test
    void platformConstraintsKeepOneVersionedRouteWithHistory() {
        RouteKey key = cluster.newRoute("home-1");
        var sql = cluster.platformSql;
        assertThatThrownBy(() -> sql.update("INSERT INTO domain_city_route (domain_code, city_id, logical_shard_id)"
                + " VALUES ('home', ?, ?)", key.cityId(), cluster.shard("home-2").logicalId()))
                .hasStackTraceContaining("duplicate key");
        assertThatThrownBy(() -> sql.update("UPDATE domain_city_route SET logical_shard_id = ? WHERE city_id = ?",
                cluster.shard("beauty-1").logicalId(), key.cityId())).hasStackTraceContaining("foreign key");
        sql.update("UPDATE domain_city_route SET routing_version = 1 WHERE city_id = ?", key.cityId());
        assertThat(cluster.routingVersion(key)).isEqualTo(2);
        assertThat(sql.queryForList("SELECT routing_version FROM routing_history WHERE city_id = ? ORDER BY 1",
                Long.class, key.cityId())).containsExactly(1L, 2L);
        assertThatThrownBy(() -> sql.update("DELETE FROM routing_history WHERE city_id = ?", key.cityId()))
                .hasStackTraceContaining("append-only");
        assertThatThrownBy(() -> sql.update("DELETE FROM domain_city_route WHERE city_id = ?", key.cityId()))
                .hasStackTraceContaining("never deleted");
        assertThatThrownBy(() -> sql.update("UPDATE logical_shard SET physical_shard_id = ? WHERE id = ?",
                cluster.shard("home-2").physicalId(), cluster.shard("home-1").logicalId()))
                .hasStackTraceContaining("re-pointed");
        assertThatThrownBy(() -> sql.update("UPDATE physical_shard SET jdbc_url = ? WHERE id = ?",
                "jdbc:postgresql://db/x?password=abc", cluster.shard("home-1").physicalId()))
                .hasStackTraceContaining("check constraint");
    }
}
