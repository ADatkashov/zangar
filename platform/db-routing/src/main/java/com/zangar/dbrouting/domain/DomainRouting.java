package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.SecretResolver;
import com.zangar.dbrouting.TransactionParticipation;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.dbrouting.registry.SnapshotRegistrySource;
import com.zangar.dbrouting.routing.Access;
import com.zangar.dbrouting.routing.ResolvedShard;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.RoutedExecutor;
import com.zangar.dbrouting.routing.ShardPools;
import com.zangar.dbrouting.routing.ShardRouter;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.SQLTransientConnectionException;
import java.time.Clock;
import java.time.Duration;
import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.AbstractDataSource;

/**
 * Routing of one domain service with exactly one shard. The whole service works on the shard named by the signed
 * snapshot file; city-bound writes additionally pass that city's route and the shard's fence. There is no fallback:
 * an invalid or expired snapshot, or a database that is not this domain's shard, yields no connection.
 *
 * <p>After a city has moved to a second shard the snapshot lists two. A service then has to name its shard
 * ({@code pinnedShard}); it serves the cities routed there and rejects the others. Choosing a shard per request is
 * not implemented.
 */
public final class DomainRouting implements AutoCloseable {
    public record Settings(String domain, Path snapshotFile, String signingKey, Duration refresh,
                           Duration maxStaleness, ShardPools.Settings pools, String pinnedShard) {
        public Settings(String domain, Path snapshotFile, String signingKey, Duration refresh,
                        Duration maxStaleness, ShardPools.Settings pools) {
            this(domain, snapshotFile, signingKey, refresh, maxStaleness, pools, null);
        }
    }

    private final String domain;
    private final SecretResolver secrets;
    private final CachedRegistry registry;
    private final ShardRouter router;
    private final ShardPools pools;
    private final DataSource dataSource = new ShardDataSource();
    private final JdbcTemplate jdbc = new JdbcTemplate(dataSource);
    /** The JDBC URL whose database has proved to be this domain's shard. */
    private volatile String verified;

    private DomainRouting(Settings settings, SecretResolver secrets, Clock clock) {
        if (settings.snapshotFile() == null || settings.snapshotFile().toString().isBlank()) {
            throw new RoutingException("routing is enabled but no snapshot file is configured");
        }
        this.domain = settings.domain();
        this.secrets = secrets;
        SingleShardSource source = new SingleShardSource(SnapshotRegistrySource.file(settings.snapshotFile(),
                new SnapshotCodec(settings.signingKey())), domain, settings.pinnedShard(), clock);
        source.load();
        this.registry = new CachedRegistry(source, settings.refresh(), settings.maxStaleness(), clock);
        this.router = new ShardRouter(registry);
        this.pools = new ShardPools(secrets, settings.pools(), clock);
    }

    /** Fails immediately when the snapshot cannot be trusted; the database is not contacted yet. */
    public static DomainRouting open(Settings settings, SecretResolver secrets, Clock clock) {
        return new DomainRouting(settings, secrets, clock);
    }

    public DataSource dataSource() {
        return dataSource;
    }

    /** A connection outside the pool (LISTEN). The caller closes it. */
    public Connection dedicatedConnection() throws SQLException {
        try {
            RegistrySnapshot.PhysicalShard shard = shard();
            Connection connection = DriverManager.getConnection(shard.jdbcUrl(), secrets.resolve(shard.usernameRef()),
                    secrets.resolve(shard.passwordRef()));
            try {
                verifyIdentity(connection, shard);
            } catch (SQLException e) {
                connection.close();
                throw e;
            }
            return connection;
        } catch (RoutingException e) {
            throw unavailable(e);
        }
    }

    /**
     * Admits a write that belongs to a city, inside the caller's transaction on {@link #dataSource()}: the city's
     * route must be writable and the shard's fence must carry the same version. The fence stays locked until commit.
     */
    public void requireWritableCity(String citySlug) {
        if (!TransactionParticipation.includes(dataSource)) {
            throw new RoutingException.RouteContextViolation("a city write needs a transaction on the routed database");
        }
        UUID city = CityIds.of(citySlug);
        ResolvedShard route = router.resolve(new RouteKey(domain, city), Access.WRITE);
        try {
            jdbc.query("SELECT set_config('zr.domain', ?, true), set_config('zr.city', ?, true),"
                    + " set_config('zr.version', ?, true)", rs -> { }, domain, city.toString(),
                    Long.toString(route.routingVersion()));
            jdbc.query("SELECT zr_assert_write(?, ?)", rs -> { }, domain, city);
        } catch (DataAccessException e) {
            if (RoutedExecutor.fenceRejected(e)) {
                router.invalidate();
                throw new RoutingException.StaleRoute("shard rejected route v" + route.routingVersion(), e);
            }
            throw e;
        }
    }

    /** The only shard of the domain. State is judged per city, except that an unreadable shard serves nothing. */
    private RegistrySnapshot.PhysicalShard shard() {
        RegistrySnapshot.PhysicalShard shard = registry.lookup(domain, SingleShardSource.OWN_SHARD).shard();
        if (!shard.state().readable()) {
            throw new RoutingException.NotAvailable("shard " + shard.code() + " is " + shard.state());
        }
        return shard;
    }

    @Override
    public void close() {
        pools.close();
    }

    private static SQLException unavailable(RoutingException e) {
        return new SQLTransientConnectionException("routed database unavailable: " + e.getMessage(), "08001", e);
    }

    private void verifyIdentity(Connection connection, RegistrySnapshot.PhysicalShard shard) throws SQLException {
        if (shard.jdbcUrl().equals(verified)) {
            return;
        }
        try (PreparedStatement statement = connection.prepareStatement("SELECT domain_code FROM zr_database_identity");
             ResultSet rows = statement.executeQuery()) {
            if (!rows.next() || !domain.equals(rows.getString(1))) {
                throw new SQLException("database of shard " + shard.code() + " does not belong to domain " + domain);
            }
        }
        if (!connection.getAutoCommit()) {
            connection.commit();
        }
        verified = shard.jdbcUrl();
    }

    /** Pool failures surface as {@link SQLException}, so callers treat them like any other database outage. */
    private final class ShardDataSource extends AbstractDataSource {
        @Override
        public Connection getConnection() throws SQLException {
            Connection connection = null;
            try {
                RegistrySnapshot.PhysicalShard shard = shard();
                connection = pools.connection(shard);
                verifyIdentity(connection, shard);
                return connection;
            } catch (RoutingException e) {
                throw unavailable(e);
            } catch (SQLException e) {
                if (connection != null) {
                    connection.close();
                }
                throw e;
            }
        }

        @Override
        public Connection getConnection(String username, String password) throws SQLException {
            throw new SQLException("explicit credentials are not supported by the routing data source");
        }
    }
}
