package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.SecretResolver;
import com.zangar.dbrouting.registry.RegistrySnapshot.PhysicalShard;
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Queue;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.function.BiConsumer;

/**
 * One Hikari pool per physical shard. A failed shard is failed fast for a cool-down period and never
 * borrows capacity or connections from another shard.
 */
public final class ShardPools implements AutoCloseable {
    public record Settings(Duration connectionTimeout, Duration socketTimeout, Duration coolDown) {
        public static Settings defaults() {
            return new Settings(Duration.ofSeconds(3), Duration.ofSeconds(30), Duration.ofSeconds(5));
        }
    }

    /** One pool as it is now; {@code pending} counts threads waiting for a connection. */
    public record Usage(String shard, int active, int idle, int max, int pending) { }

    /** Failure reasons reported to {@link #onFailure}. */
    public static final String UNREACHABLE = "shard_unreachable";
    public static final String COOLING_DOWN = "shard_cooling_down";
    public static final String EXHAUSTED = "pool_exhausted";

    private volatile BiConsumer<String, String> failures = (shard, reason) -> { };
    private final SecretResolver secrets;
    private final Settings settings;
    private final Clock clock;
    private final Map<UUID, Pool> pools = new ConcurrentHashMap<>();
    private final Map<UUID, Instant> downUntil = new ConcurrentHashMap<>();
    /** Replaced pools that still have borrowed connections. */
    private final Queue<HikariDataSource> retired = new ConcurrentLinkedQueue<>();

    private record Pool(PhysicalShard config, HikariDataSource dataSource) { }

    public ShardPools(SecretResolver secrets, Settings settings, Clock clock) {
        this.secrets = secrets;
        this.settings = settings;
        this.clock = clock;
    }

    /** Reports refused connections as (shard code, reason). */
    public void onFailure(BiConsumer<String, String> listener) {
        this.failures = listener;
    }

    public List<Usage> usage() {
        return pools.values().stream().map(pool -> {
            var live = pool.dataSource().getHikariPoolMXBean();
            return new Usage(pool.config().code(), live == null ? 0 : live.getActiveConnections(),
                    live == null ? 0 : live.getIdleConnections(), pool.dataSource().getMaximumPoolSize(),
                    live == null ? 0 : live.getThreadsAwaitingConnection());
        }).toList();
    }

    public Connection connection(PhysicalShard shard) throws SQLException {
        Instant until = downUntil.get(shard.id());
        if (until != null && clock.instant().isBefore(until)) {
            failures.accept(shard.code(), COOLING_DOWN);
            throw new RoutingException.ShardUnavailable("shard " + shard.code() + " is cooling down", null);
        }
        HikariDataSource dataSource = pool(shard);
        try {
            Connection connection = dataSource.getConnection();
            downUntil.remove(shard.id());
            return connection;
        } catch (SQLException e) {
            if (dataSource.isClosed()) {
                // Replaced and drained between the lookup and the checkout.
                return connection(shard);
            }
            if (exhausted(dataSource)) {
                // Every connection is in use: this caller fails, but the shard is busy, not down.
                failures.accept(shard.code(), EXHAUSTED);
                throw new RoutingException.ShardUnavailable("shard " + shard.code() + " has no free connection", e);
            }
            throw unreachable(shard, e);
        }
    }

    private static boolean exhausted(HikariDataSource dataSource) {
        var pool = dataSource.getHikariPoolMXBean();
        return pool != null && pool.getActiveConnections() >= dataSource.getMaximumPoolSize();
    }

    /** Starts the cool-down of this shard only; also used when a pooled connection turns out to be dead. */
    RoutingException.ShardUnavailable unreachable(PhysicalShard shard, SQLException cause) {
        downUntil.put(shard.id(), clock.instant().plus(settings.coolDown()));
        failures.accept(shard.code(), UNREACHABLE);
        return new RoutingException.ShardUnavailable("shard " + shard.code() + " is unreachable", cause);
    }

    /** Actively probes one shard; used for health reporting. Never affects other shards. */
    public boolean healthy(PhysicalShard shard) {
        downUntil.remove(shard.id());
        try (Connection connection = connection(shard)) {
            if (connection.isValid((int) Math.max(1, settings.connectionTimeout().toSeconds()))) {
                return true;
            }
        } catch (SQLException | RoutingException e) {
            // reported as unhealthy below
        }
        downUntil.put(shard.id(), clock.instant().plus(settings.coolDown()));
        return false;
    }

    private HikariDataSource pool(PhysicalShard shard) {
        retired.removeIf(ShardPools::closeIfDrained);
        return pools.compute(shard.id(), (id, existing) -> {
            if (existing != null && sameConnectionSettings(existing.config(), shard)) {
                return existing;
            }
            // Build first: if this fails, the existing pool stays usable.
            Pool replacement = new Pool(shard, create(shard));
            if (existing != null) {
                retire(existing.dataSource());
            }
            return replacement;
        }).dataSource();
    }

    /** Closes idle connections now and borrowed ones on return, without interrupting their transactions. */
    private void retire(HikariDataSource dataSource) {
        var pool = dataSource.getHikariPoolMXBean();
        if (pool != null) {
            pool.softEvictConnections();
        }
        retired.add(dataSource);
    }

    private static boolean closeIfDrained(HikariDataSource dataSource) {
        var pool = dataSource.getHikariPoolMXBean();
        if (pool != null && pool.getActiveConnections() > 0) {
            return false;
        }
        dataSource.close();
        return true;
    }

    private static boolean sameConnectionSettings(PhysicalShard a, PhysicalShard b) {
        return a.jdbcUrl().equals(b.jdbcUrl()) && a.usernameRef().equals(b.usernameRef())
                && a.passwordRef().equals(b.passwordRef()) && a.poolMaxSize() == b.poolMaxSize();
    }

    private HikariDataSource create(PhysicalShard shard) {
        HikariConfig config = new HikariConfig();
        config.setPoolName("shard-" + shard.code());
        config.setJdbcUrl(shard.jdbcUrl());
        config.setUsername(secrets.resolve(shard.usernameRef()));
        config.setPassword(secrets.resolve(shard.passwordRef()));
        config.setMaximumPoolSize(shard.poolMaxSize());
        config.setMinimumIdle(0);
        config.setConnectionTimeout(settings.connectionTimeout().toMillis());
        config.setValidationTimeout(Math.min(settings.connectionTimeout().toMillis(), 2000));
        config.setInitializationFailTimeout(-1);
        config.addDataSourceProperty("connectTimeout", Long.toString(settings.connectionTimeout().toSeconds()));
        config.addDataSourceProperty("socketTimeout", Long.toString(settings.socketTimeout().toSeconds()));
        return new HikariDataSource(config);
    }

    @Override
    public void close() {
        pools.values().forEach(pool -> pool.dataSource().close());
        pools.clear();
        retired.forEach(HikariDataSource::close);
        retired.clear();
    }
}
