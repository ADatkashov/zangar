package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.events.Event;
import com.zangar.dbrouting.events.IdempotentConsumer;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.ShardState;
import com.zangar.dbrouting.routing.RouteKey;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Consumer;
import javax.sql.DataSource;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class CityMigrationTest {
    private static Cluster cluster;

    @BeforeAll
    static void start() {
        cluster = Cluster.get();
    }

    private static CityMigrator migrator(Consumer<CityMigrator.Step> listener) {
        return new CityMigrator(cluster.platform, cluster.connector, listener);
    }

    private static CityMigrator.Request request(RouteKey key, String target, boolean dryRun, boolean replace) {
        return new CityMigrator.Request(Cluster.HOME_PLAN, key.cityId(), cluster.shard(target).logicalId(), dryRun,
                replace);
    }

    private static String status(RouteKey key) {
        return cluster.platformSql.queryForObject("SELECT status FROM shard_migration WHERE city_id = ? "
                + "ORDER BY started_at DESC LIMIT 1", String.class, key.cityId());
    }

    @Test
    void movesDataAndInboxKeepsSourceAndFencesStaleInstances() {
        RouteKey key = cluster.newRoute("home-1");
        try (var stale = cluster.instance(); var fresh = cluster.instance()) {
            for (int i = 0; i < 5; i++) {
                stale.book(key, "n" + i);
            }
            Event event = new Event(UUID.randomUUID(), "home", key.cityId(), "t", "1", "{}");
            var consumer = new IdempotentConsumer("test", stale.dataSource);
            assertThat(stale.executor.write(key, () -> consumer.handle(event, jdbc -> { }))).isTrue();

            var dry = migrator(s -> { }).migrate(request(key, "home-2", true, false));
            assertThat(dry.rows()).containsEntry("booking", 5L).containsEntry("event_inbox", 1L);
            assertThat(cluster.count("home-2", "booking", key.cityId())).isZero();
            assertThat(status(key)).isEqualTo("DRY_RUN");

            var result = migrator(s -> { }).migrate(request(key, "home-2", false, false));
            assertThat(result.reached()).isEqualTo(CityMigrator.Step.SWITCHED);
            assertThat(result.routingVersion()).isEqualTo(3);
            assertThat(cluster.count("home-2", "booking", key.cityId())).isEqualTo(5);
            assertThat(cluster.count("home-2", "booking_line", key.cityId())).isEqualTo(5);
            assertThat(cluster.count("home-1", "booking", key.cityId())).as("source is kept").isEqualTo(5);

            assertThatThrownBy(() -> stale.book(key, "stale")).isInstanceOf(RoutingException.StaleRoute.class);
            stale.book(key, "retried");
            fresh.book(key, "fresh");
            assertThat(cluster.count("home-2", "booking", key.cityId())).isEqualTo(7);
            assertThat(fresh.executor.write(key, () -> new IdempotentConsumer("test", fresh.dataSource)
                    .handle(event, jdbc -> { }))).as("dedup survives the move").isFalse();
        }
        assertThatThrownBy(() -> migrator(s -> { }).rollback(cluster.platformSql.queryForObject(
                "SELECT id FROM shard_migration WHERE city_id = ? AND status = 'SWITCHED'", UUID.class, key.cityId())))
                .hasMessageContaining("cannot be rolled back");
        // Moving back must be told to overwrite the stale copy left on the old shard.
        assertThatThrownBy(() -> migrator(s -> { }).migrate(request(key, "home-1", false, false)))
                .hasMessageContaining("already has rows");
        migrator(s -> { }).migrate(request(key, "home-1", false, true));
        assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(7);
    }

    @Test
    void concurrentWritersLoseNothingAndNeverSplit() throws Exception {
        RouteKey key = cluster.newRoute("home-1");
        Set<UUID> acknowledged = ConcurrentHashMap.newKeySet();
        AtomicBoolean stop = new AtomicBoolean();
        AtomicInteger rejected = new AtomicInteger();
        var instances = List.of(cluster.instance(), cluster.instance(), cluster.instance());
        try (var pool = Executors.newFixedThreadPool(6)) {
            var writers = new java.util.ArrayList<java.util.concurrent.Future<?>>();
            for (int i = 0; i < 6; i++) {
                var instance = instances.get(i % instances.size());
                writers.add(pool.submit(() -> {
                    while (!stop.get()) {
                        try {
                            acknowledged.add(instance.book(key, "c"));
                        } catch (RoutingException.StaleRoute | RoutingException.NotAvailable e) {
                            rejected.incrementAndGet();
                            instance.router.invalidate();
                            Thread.onSpinWait();
                        }
                    }
                }));
            }
            try {
                await(() -> acknowledged.size() >= 50);
                // Writers continue between the initial copy and the fence; the final sync must pick them up.
                migrator(step -> {
                    if (step == CityMigrator.Step.INITIAL_COPY || step == CityMigrator.Step.FENCED) {
                        sleep(300);
                    }
                }).migrate(request(key, "home-2", false, false));
                int atSwitch = acknowledged.size();
                await(() -> acknowledged.size() >= atSwitch + 50);
            } finally {
                stop.set(true);
            }
            for (var writer : writers) {
                writer.get(30, TimeUnit.SECONDS);
            }
        } finally {
            instances.forEach(Cluster.Instance::close);
        }
        var target = cluster.shard("home-2").sql().queryForList("SELECT id FROM booking WHERE city_id = ?",
                UUID.class, key.cityId());
        assertThat(target).containsExactlyInAnyOrderElementsOf(acknowledged);
        var source = cluster.shard("home-1").sql().queryForList("SELECT id FROM booking WHERE city_id = ?",
                UUID.class, key.cityId());
        assertThat(acknowledged).containsAll(source);
        assertThat(rejected.get()).as("writes are refused during the move, not queued").isPositive();
    }

    @Test
    void failureBeforeTheSwitchRollsBackToTheSource() {
        RouteKey key = cluster.newRoute("home-1");
        try (var app = cluster.instance()) {
            app.book(key, "a");
            assertThatThrownBy(() -> migrator(step -> {
                if (step == CityMigrator.Step.FINAL_SYNC) {
                    cluster.shard("home-2").sql().execute("ALTER TABLE booking DISABLE TRIGGER zr_fence");
                    cluster.shard("home-2").sql().update("UPDATE booking SET note = 'corrupt' WHERE city_id = ?",
                            key.cityId());
                    cluster.shard("home-2").sql().execute("ALTER TABLE booking ENABLE TRIGGER zr_fence");
                }
            }).migrate(request(key, "home-2", false, false))).hasMessageContaining("verification failed");
            assertThat(status(key)).isEqualTo("ROLLED_BACK");
            app.router.invalidate();
            app.book(key, "b");
            assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(2);
        }
    }

    @Test
    void deadOrchestratorLeavesWritesRejectedUntilRollback() {
        for (CityMigrator.Step crashAt : List.of(CityMigrator.Step.INITIAL_COPY, CityMigrator.Step.FENCED,
                CityMigrator.Step.VERIFIED)) {
            RouteKey key = cluster.newRoute("home-1");
            try (var app = cluster.instance()) {
                app.book(key, "a");
                assertThatThrownBy(() -> migrator(step -> {
                    if (step == crashAt) {
                        throw new AssertionError("crash");
                    }
                }).migrate(request(key, "home-2", false, false))).isInstanceOf(AssertionError.class);
                if (crashAt != CityMigrator.Step.INITIAL_COPY) {
                    assertThatThrownBy(() -> app.book(key, "no")).isInstanceOf(RoutingException.class);
                }
                assertThatThrownBy(() -> migrator(s -> { }).migrate(request(key, "home-2", false, true)))
                        .isInstanceOf(RuntimeException.class);
                assertThatThrownBy(() -> cluster.admin.setRouteState("home", key.cityId(),
                        com.zangar.dbrouting.registry.ShardState.ACTIVE)).hasMessageContaining("in progress");
                UUID id = cluster.platformSql.queryForObject("SELECT id FROM shard_migration WHERE city_id = ?",
                        UUID.class, key.cityId());
                migrator(s -> { }).rollback(id);
                app.router.invalidate();
                app.book(key, "b");
                assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(2);
            }
        }
    }

    @Test
    void aRollbackAgainstALiveOrchestratorWins() {
        for (CityMigrator.Step at : List.of(CityMigrator.Step.INITIAL_COPY, CityMigrator.Step.FINAL_SYNC,
                CityMigrator.Step.VERIFIED)) {
            RouteKey key = cluster.newRoute("home-1");
            try (var app = cluster.instance()) {
                app.book(key, "a");
                assertThatThrownBy(() -> migrator(step -> {
                    if (step == at) {
                        migrator(s -> { }).rollback(cluster.platformSql.queryForObject(
                                "SELECT id FROM shard_migration WHERE city_id = ?", UUID.class, key.cityId()));
                    }
                }).migrate(request(key, "home-2", false, false))).isInstanceOf(RoutingException.class);
                assertThat(status(key)).isEqualTo("ROLLED_BACK");
                app.router.invalidate();
                app.book(key, "b");
                assertThat(cluster.count("home-1", "booking", key.cityId())).isEqualTo(2);
            }
        }
    }

    /**
     * The orchestrator dies between the two fence changes of the switch, or after both and before the registry
     * commit. Nothing may accept writes meanwhile, and the operator can finish the move or take it back.
     */
    @Test
    void aCrashInTheMiddleOfTheSwitchLeavesNoWriterAndCanBeResumedOrRolledBack() {
        for (boolean betweenFences : new boolean[] {true, false}) {
            for (boolean resume : new boolean[] {true, false}) {
                RouteKey key = cluster.newRoute("home-1");
                try (var stale = cluster.instance(); var fresh = cluster.instance()) {
                    stale.book(key, "a");
                    assertThatThrownBy(() -> crashingMigrator(betweenFences)
                            .migrate(request(key, "home-2", false, false))).isInstanceOf(AssertionError.class);
                    assertThat(status(key)).isEqualTo("VERIFIED");
                    assertThat(fence("home-1", key)).isEqualTo("MOVED");
                    assertThat(fence("home-2", key)).isEqualTo(betweenFences ? "IMPORTING" : "OPEN");
                    assertThatThrownBy(() -> stale.book(key, "stale")).isInstanceOf(RoutingException.class);
                    assertThatThrownBy(() -> fresh.book(key, "fresh")).isInstanceOf(RoutingException.class);

                    UUID id = cluster.platformSql.queryForObject("SELECT id FROM shard_migration WHERE city_id = ?",
                            UUID.class, key.cityId());
                    if (resume) {
                        assertThat(migrator(s -> { }).resume(id, Cluster.HOME_PLAN).reached())
                                .isEqualTo(CityMigrator.Step.SWITCHED);
                    } else {
                        migrator(s -> { }).rollback(id);
                    }
                    stale.router.invalidate();
                    fresh.router.invalidate();
                    stale.book(key, "b");
                    fresh.book(key, "c");
                    String owner = resume ? "home-2" : "home-1";
                    assertThat(cluster.count(owner, "booking", key.cityId())).isEqualTo(3);
                    assertThat(cluster.count(resume ? "home-1" : "home-2", "booking", key.cityId()))
                            .isLessThanOrEqualTo(1);
                }
            }
        }
    }

    private static String fence(String shard, RouteKey key) {
        return cluster.shard(shard).sql().queryForObject("SELECT state FROM route_fence WHERE city_id = ?",
                String.class, key.cityId());
    }

    /** Dies, as a killed process would, at the chosen statement of the switch; no failure handling runs. */
    private static CityMigrator crashingMigrator(boolean betweenFences) {
        AtomicBoolean switching = new AtomicBoolean();
        ShardConnector connector = shard -> {
            DataSource real = cluster.connector.connect(shard);
            return !shard.code().equals("home-2") ? real : intercept(real, () -> {
                if (betweenFences && switching.get()) {
                    throw new AssertionError("crash");
                }
            });
        };
        DataSource platform = proxy(DataSource.class, (method, args) -> switch (method) {
            case "getConnection" -> crashingAt(cluster.platform.getConnection(),
                    betweenFences ? null : "SET status = 'SWITCHED'");
            case "hashCode" -> System.identityHashCode(cluster);
            default -> "platform";
        });
        return new CityMigrator(platform, connector, step -> {
            if (step == CityMigrator.Step.VERIFIED) {
                switching.set(true);
            }
        });
    }

    private static Connection crashingAt(Connection real, String statement) {
        return proxy(Connection.class, (method, args) -> {
            if (statement != null && method.equals("prepareStatement") && args[0].toString().contains(statement)) {
                throw new AssertionError("crash");
            }
            try {
                return Connection.class.getMethod(method, types(method, args)).invoke(real, args);
            } catch (InvocationTargetException e) {
                throw e.getCause();
            }
        });
    }

    private static Class<?>[] types(String name, Object[] args) {
        int count = args == null ? 0 : args.length;
        return java.util.Arrays.stream(Connection.class.getMethods())
                .filter(m -> m.getName().equals(name) && m.getParameterCount() == count)
                .filter(m -> java.util.stream.IntStream.range(0, count).allMatch(i -> args[i] == null
                        || java.lang.invoke.MethodType.methodType(m.getParameterTypes()[i]).wrap().returnType()
                                .isInstance(args[i])))
                .findFirst().orElseThrow().getParameterTypes();
    }

    @Test
    void preflightRefusesSequenceKeys() {
        RouteKey key = cluster.newRoute("home-1");
        for (String shard : List.of("home-1", "home-2")) {
            cluster.shard(shard).sql().execute("CREATE TABLE numbered (id serial PRIMARY KEY, city_id uuid)");
        }
        try {
            var tables = new java.util.ArrayList<>(Cluster.HOME_PLAN.tables());
            tables.add(new TablePlan.Table("numbered", "city_id = ?"));
            assertThatThrownBy(() -> migrator(s -> { }).migrate(new CityMigrator.Request(
                    new TablePlan("home", tables), key.cityId(), cluster.shard("home-2").logicalId(), true, false)))
                    .hasMessageContaining("sequence");
        } finally {
            for (String shard : List.of("home-1", "home-2")) {
                cluster.shard(shard).sql().execute("DROP TABLE numbered");
            }
        }
    }

    @Test
    void preflightRefusesIncompletePlansAndForeignShards() {
        RouteKey key = cluster.newRoute("home-1");
        var partial = new TablePlan("home", List.of(new TablePlan.Table("booking", "city_id = ?")));
        assertThatThrownBy(() -> migrator(s -> { }).migrate(new CityMigrator.Request(partial, key.cityId(),
                cluster.shard("home-2").logicalId(), true, false))).hasMessageContaining("booking_line");
        assertThatThrownBy(() -> migrator(s -> { }).migrate(request(key, "beauty-1", false, false)))
                .hasMessageContaining("belongs to domain beauty");
        assertThat(cluster.routingVersion(key)).isEqualTo(1);
    }

    @Test
    void aStaleRequestCannotTouchACityThatAlreadyMoved() {
        RouteKey key = cluster.newRoute("home-1");
        var calls = new AtomicInteger();
        try (var app = cluster.instance()) {
            app.book(key, "before");
            // Another migration wins between the stale request's plan and its journal entry.
            ShardConnector overtaken = shard -> {
                if (calls.incrementAndGet() == 2) {
                    migrator(s -> { }).migrate(request(key, "home-2", false, false));
                    app.router.invalidate();
                    app.book(key, "after the other switch");
                }
                return cluster.connector.connect(shard);
            };
            assertThatThrownBy(() -> new CityMigrator(cluster.platform, overtaken)
                    .migrate(request(key, "home-2", false, true))).hasMessageContaining("route changed");
            app.book(key, "still writable");
            assertThat(cluster.count("home-2", "booking", key.cityId())).isEqualTo(3);
        }
    }

    @Test
    void cutoverNeedsAnActiveTargetAndHoldsItsStateUntilDone() throws InterruptedException {
        UUID target = cluster.shard("home-2").physicalId();
        RouteKey refused = cluster.newRoute("home-1");
        try {
            assertThatThrownBy(() -> migrator(step -> {
                if (step == CityMigrator.Step.VERIFIED) {
                    cluster.admin.setShardState(target, ShardState.DRAINING);
                }
            }).migrate(request(refused, "home-2", false, false))).hasMessageContaining("DRAINING");
        } finally {
            cluster.admin.setShardState(target, ShardState.ACTIVE);
        }

        RouteKey key = cluster.newRoute("home-1");
        var verified = new AtomicBoolean();
        var overlapped = new AtomicBoolean();
        var maintenance = new Thread(() -> cluster.admin.setShardState(target, ShardState.MAINTENANCE));
        ShardConnector connector = shard -> intercept(cluster.connector.connect(shard), () -> {
            if (shard.code().equals("home-1") && verified.compareAndSet(true, false)) {
                maintenance.start();
                sleep(1000);
                overlapped.set(!maintenance.isAlive());
            }
        });
        try {
            new CityMigrator(cluster.platform, connector,
                    step -> verified.set(step == CityMigrator.Step.VERIFIED))
                    .migrate(request(key, "home-2", false, false));
            maintenance.join(30_000);
            assertThat(overlapped).as("maintenance waited for the cutover").isFalse();
            assertThat(cluster.shard("home-2").sql().queryForObject(
                    "SELECT state FROM route_fence WHERE city_id = ?", String.class, key.cityId()))
                    .isEqualTo("FENCED");
        } finally {
            maintenance.join(30_000);
            cluster.admin.setShardState(target, ShardState.ACTIVE);
        }
    }

    @Test
    void aRetainedChildCanMoveToAnotherParentDuringTheCopy() {
        RouteKey key = cluster.newRoute("home-1");
        try (var app = cluster.instance()) {
            UUID old = app.book(key, "a");
            migrator(step -> {
                if (step == CityMigrator.Step.INITIAL_COPY) {
                    UUID next = app.book(key, "b");
                    app.executor.write(key, () -> {
                        app.jdbc.update("UPDATE booking_line SET booking_id = ? WHERE booking_id = ?", next, old);
                        return app.jdbc.update("DELETE FROM booking WHERE id = ?", old);
                    });
                }
            }).migrate(request(key, "home-2", false, false));
            assertThat(cluster.count("home-2", "booking", key.cityId())).isOne();
            assertThat(cluster.count("home-2", "booking_line", key.cityId())).isEqualTo(2);
        }
    }

    @Test
    void preflightRefusesASequenceThatOnlyTheTargetHas() {
        RouteKey key = cluster.newRoute("home-1");
        cluster.shard("home-1").sql().execute("CREATE TABLE numbered (id bigint PRIMARY KEY, city_id uuid)");
        cluster.shard("home-2").sql().execute("CREATE TABLE numbered (id bigserial PRIMARY KEY, city_id uuid)");
        try {
            var tables = new java.util.ArrayList<>(Cluster.HOME_PLAN.tables());
            tables.add(new TablePlan.Table("numbered", "city_id = ?"));
            assertThatThrownBy(() -> migrator(s -> { }).migrate(new CityMigrator.Request(
                    new TablePlan("home", tables), key.cityId(), cluster.shard("home-2").logicalId(), true, false)))
                    .hasMessageContaining("sequence");
        } finally {
            for (String shard : List.of("home-1", "home-2")) {
                cluster.shard(shard).sql().execute("DROP TABLE numbered");
            }
        }
    }

    @Test
    void aFailedSessionSetupReturnsTheConnection() {
        RouteKey key = cluster.newRoute("home-1");
        var open = new AtomicInteger();
        ShardConnector failing = shard -> proxy(DataSource.class, (method, args) -> {
            open.incrementAndGet();
            return proxy(Connection.class, (call, callArgs) -> {
                if (call.equals("close")) {
                    open.decrementAndGet();
                    return null;
                }
                throw new SQLException("session setup failed");
            });
        });
        assertThatThrownBy(() -> new CityMigrator(cluster.platform, failing)
                .migrate(request(key, "home-2", true, false))).hasMessageContaining("session setup failed");
        assertThat(open).hasValue(0);
    }

    @FunctionalInterface
    private interface Call {
        Object apply(String method, Object[] args) throws Throwable;
    }

    private static <T> T proxy(Class<T> type, Call call) {
        return type.cast(Proxy.newProxyInstance(type.getClassLoader(), new Class<?>[] {type},
                (self, method, args) -> method.getName().equals("equals") ? self == args[0]
                        : call.apply(method.getName(), args)));
    }

    private static DataSource intercept(DataSource real, Runnable beforeConnect) {
        return proxy(DataSource.class, (method, args) -> switch (method) {
            case "getConnection" -> {
                beforeConnect.run();
                yield real.getConnection();
            }
            // Spring keys its connection binding on the data source.
            case "hashCode" -> real.hashCode();
            default -> real.toString();
        });
    }

    private static void sleep(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void await(java.util.function.BooleanSupplier condition) {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(60);
        while (!condition.getAsBoolean()) {
            assertThat(System.nanoTime()).isLessThan(deadline);
            sleep(10);
        }
    }
}
