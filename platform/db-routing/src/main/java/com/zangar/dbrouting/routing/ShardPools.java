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
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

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

    private final SecretResolver secrets;
    private final Settings settings;
    private final Clock clock;
    private final Map<UUID, Pool> pools = new ConcurrentHashMap<>();
    private final Map<UUID, Instant> downUntil = new ConcurrentHashMap<>();

    private record Pool(PhysicalShard config, HikariDataSource dataSource) { }

    public ShardPools(SecretResolver secrets, Settings settings, Clock clock) {
        this.secrets = secrets;
        this.settings = settings;
        this.clock = clock;
    }

    public Connection connection(PhysicalShard shard) throws SQLException {
        Instant until = downUntil.get(shard.id());
        if (until != null && clock.instant().isBefore(until)) {
            throw new RoutingException.ShardUnavailable("shard " + shard.code() + " is cooling down", null);
        }
        try {
            Connection connection = pool(shard).getConnection();
            downUntil.remove(shard.id());
            return connection;
        } catch (SQLException e) {
            throw unreachable(shard, e);
        }
    }

    /** Starts the cool-down of this shard only; also used when a pooled connection turns out to be dead. */
    RoutingException.ShardUnavailable unreachable(PhysicalShard shard, SQLException cause) {
        downUntil.put(shard.id(), clock.instant().plus(settings.coolDown()));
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
        return pools.compute(shard.id(), (id, existing) -> {
            if (existing != null && sameConnectionSettings(existing.config(), shard)) {
                return existing;
            }
            if (existing != null) {
                existing.dataSource().close();
            }
            return new Pool(shard, create(shard));
        }).dataSource();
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
    }
}
