package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.SecretResolver;
import com.zangar.dbrouting.TransactionParticipation;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.RegistrySource;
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
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Supplier;
import java.util.stream.Collectors;
import javax.sql.DataSource;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.AbstractDataSource;

/**
 * Routing of one domain service. It works on the shards named by the signed
 * snapshot file; city-bound writes additionally pass that city's route and the shard's fence. There is no fallback:
 * an invalid or expired snapshot, or a database that is not this domain's shard, yields no connection.
 *
 * <p>After a city has moved to a second shard the snapshot lists two. A service that cannot choose names its shard
 * ({@code pinnedShard}); it serves the cities routed there and rejects the others. A service that routes each request
 * names its {@code primaryShard} (the home of global tables) instead: while the snapshot lists several shards, every
 * database access must run inside {@link #on}, and an access outside it gets no connection.
 */
public final class DomainRouting implements AutoCloseable {
    public record Settings(String domain, Path snapshotFile, String signingKey, Duration refresh,
                           Duration maxStaleness, ShardPools.Settings pools, String pinnedShard,
                           String primaryShard) {
        public Settings(String domain, Path snapshotFile, String signingKey, Duration refresh,
                        Duration maxStaleness, ShardPools.Settings pools) {
            this(domain, snapshotFile, signingKey, refresh, maxStaleness, pools, null, null);
        }

        public Settings(String domain, Path snapshotFile, String signingKey, Duration refresh,
                        Duration maxStaleness, ShardPools.Settings pools, String pinnedShard) {
            this(domain, snapshotFile, signingKey, refresh, maxStaleness, pools, pinnedShard, null);
        }
    }

    /** The shard bound to this thread; closing restores the previous one. */
    public interface Binding extends AutoCloseable {
        @Override
        void close();
    }

    private final String domain;
    private final SecretResolver secrets;
    private final CachedRegistry registry;
    /** The snapshot as published, before it is narrowed to the shards this service works on. */
    private final RegistrySource published;
    private final Clock clock;
    private final ShardRouter router;
    private final ShardPools pools;
    /** Reads and writes outside the caller's transaction; a separate pool, so they cannot starve it. */
    private final ShardPools sidePools;
    /** Connections that hold cross-shard locks while other work runs; separate for the same reason. */
    private final ShardPools lockPools;
    private final String primaryShard;
    private final ThreadLocal<String> bound = new ThreadLocal<>();
    private final DataSource dataSource = new ShardDataSource(this::shard, this::mainPools);
    private final Map<String, DataSource> sides = new ConcurrentHashMap<>();
    private final JdbcTemplate jdbc = new JdbcTemplate(dataSource);
    /** JDBC URLs whose databases have proved to be shards of this domain. */
    private final Set<String> verified = ConcurrentHashMap.newKeySet();

    private DomainRouting(Settings settings, SecretResolver secrets, Clock clock) {
        if (settings.snapshotFile() == null || settings.snapshotFile().toString().isBlank()) {
            throw new RoutingException("routing is enabled but no snapshot file is configured");
        }
        this.domain = settings.domain();
        this.secrets = secrets;
        this.published = SnapshotRegistrySource.file(settings.snapshotFile(),
                new SnapshotCodec(settings.signingKey()));
        this.clock = clock;
        SingleShardSource source = new SingleShardSource(published, domain, settings.pinnedShard(), settings.primaryShard(),
                clock);
        source.load();
        this.registry = new CachedRegistry(source, settings.refresh(), settings.maxStaleness(), clock);
        this.router = new ShardRouter(registry);
        this.pools = new ShardPools(secrets, settings.pools(), clock);
        this.sidePools = new ShardPools(secrets, settings.pools(), clock);
        this.lockPools = new ShardPools(secrets, settings.pools(), clock);
        this.primaryShard = settings.primaryShard() == null || settings.primaryShard().isBlank()
                ? null : settings.primaryShard();
    }

    /** Fails immediately when the snapshot cannot be trusted; the database is not contacted yet. */
    public static DomainRouting open(Settings settings, SecretResolver secrets, Clock clock) {
        return new DomainRouting(settings, secrets, clock);
    }

    public DataSource dataSource() {
        return dataSource;
    }

    private ShardPools mainPools() {
        return pools;
    }

    /** True while the snapshot lists several shards of the domain and this service chooses between them. */
    public boolean sharded() {
        return primaryShard != null && registry.snapshot().shards().size() > 1;
    }

    /** Every shard of the domain, the primary first. */
    public List<String> shardCodes() {
        return registry.snapshot().shards().stream().map(RegistrySnapshot.PhysicalShard::code)
                .sorted((a, b) -> a.equals(primaryShard) ? -1 : b.equals(primaryShard) ? 1 : a.compareTo(b))
                .toList();
    }

    public String primaryShard() {
        return primaryShard;
    }

    /** The shard this thread works on: the bound one, or nothing. */
    public Optional<String> boundShard() {
        return Optional.ofNullable(bound.get());
    }

    /** Directs this thread's connections to one shard. The shard cannot change inside a transaction. */
    public Binding bind(String shardCode) {
        String previous = bound.get();
        if (!shardCode.equals(previous) && TransactionParticipation.includes(dataSource)) {
            throw new RoutingException.RouteContextViolation("the shard cannot change inside an active transaction");
        }
        bound.set(shardCode);
        return () -> {
            if (previous == null) {
                bound.remove();
            } else {
                bound.set(previous);
            }
        };
    }

    public <T> T on(String shardCode, Supplier<T> work) {
        try (Binding binding = bind(shardCode)) {
            return work.get();
        }
    }

    /** The shard that owns a city. Fails when the city has no route or cannot be read now. */
    public String shardOfCity(UUID cityId) {
        ResolvedShard route = router.resolve(new RouteKey(domain, cityId), Access.READ);
        return route.shard().code();
    }

    /** Cities the registry gives to another shard than this one: rows of theirs here are retained copies. */
    public Set<UUID> citiesOutside(String shardCode) {
        RegistrySnapshot snapshot = registry.snapshot();
        UUID own = named(snapshot, shardCode).id();
        return snapshot.routes().stream()
                .filter(r -> !r.cityId().equals(SingleShardSource.OWN_SHARD) && !r.physicalShardId().equals(own))
                .map(RegistrySnapshot.Route::cityId).collect(Collectors.toSet());
    }

    /** One shard's database outside any transaction on {@link #dataSource()}, whatever this thread is bound to. */
    public DataSource sideDataSource(String shardCode) {
        return sides.computeIfAbsent(shardCode,
                code -> new ShardDataSource(() -> readable(named(registry.snapshot(), code)), () -> sidePools));
    }

    /**
     * Another shard of this domain, for keeping its read copies current; a service pinned to one shard reaches no
     * other one otherwise. Fails when the unexpired snapshot does not list it.
     */
    public DataSource peerDataSource(String shardCode) {
        return new ShardDataSource(() -> {
            RegistrySnapshot snapshot = published.load();
            if (snapshot.expiresAt() == null || snapshot.expired(clock.instant())) {
                throw new RoutingException("registry snapshot expired");
            }
            return readable(snapshot.shards().stream()
                    .filter(s -> s.domain().equals(domain) && s.code().equals(shardCode)).findFirst()
                    .orElseThrow(() -> new RoutingException.Unroutable("unknown shard of domain " + domain)));
        }, () -> sidePools);
    }

    /** The primary shard, for transactions that only hold locks shared by all instances. */
    public DataSource lockDataSource() {
        return new ShardDataSource(() -> readable(named(registry.snapshot(), primaryShard)), () -> lockPools);
    }

    /** Reloads the snapshot at the next access; called when a shard reports a route as stale. */
    public void invalidate() {
        router.invalidate();
    }

    /** A connection outside the pool (LISTEN). The caller closes it. */
    public Connection dedicatedConnection() throws SQLException {
        return dedicatedConnection(null);
    }

    /** The same for a named shard; without a name, the only shard, or the primary of several. */
    public Connection dedicatedConnection(String shardCode) throws SQLException {
        try {
            RegistrySnapshot.PhysicalShard shard = shardCode != null ? readable(named(registry.snapshot(), shardCode))
                    : sharded() ? readable(named(registry.snapshot(), primaryShard)) : shard();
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
        if (!route.shard().id().equals(shard().id())) {
            router.invalidate();
            throw new RoutingException.StaleRoute("the city belongs to shard " + route.shard().code(), null);
        }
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

    /**
     * The shard of this thread. State is judged per city, except that an unreadable shard serves nothing. With several
     * shards there is no default: guessing one could show the retained copy of a city that has moved.
     */
    private RegistrySnapshot.PhysicalShard shard() {
        RegistrySnapshot.PhysicalShard own = registry.lookup(domain, SingleShardSource.OWN_SHARD).shard();
        if (!sharded()) {
            return readable(own);
        }
        String code = bound.get();
        if (code == null) {
            throw new RoutingException.RouteContextViolation("no shard is bound to this thread");
        }
        return readable(named(registry.snapshot(), code));
    }

    private RegistrySnapshot.PhysicalShard named(RegistrySnapshot snapshot, String code) {
        return snapshot.shards().stream().filter(s -> s.code().equals(code)).findFirst()
                .orElseThrow(() -> new RoutingException.Unroutable("unknown shard of domain " + domain));
    }

    private static RegistrySnapshot.PhysicalShard readable(RegistrySnapshot.PhysicalShard shard) {
        if (!shard.state().readable()) {
            throw new RoutingException.NotAvailable("shard " + shard.code() + " is " + shard.state());
        }
        return shard;
    }

    @Override
    public void close() {
        pools.close();
        sidePools.close();
        lockPools.close();
    }

    private static SQLException unavailable(RoutingException e) {
        return new SQLTransientConnectionException("routed database unavailable: " + e.getMessage(), "08001", e);
    }

    private void verifyIdentity(Connection connection, RegistrySnapshot.PhysicalShard shard) throws SQLException {
        if (verified.contains(shard.jdbcUrl())) {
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
        verified.add(shard.jdbcUrl());
    }

    /**
     * Tells the database that a routing service reads it, so that it hides the rows of cities it does not serve
     * (merged lists would show them twice, and stale). A session setting: it holds for the pooled connection.
     */
    private static void markRouted(Connection connection) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement("SELECT set_config('zr.routed', 'on', false)")) {
            statement.execute();
        }
        if (!connection.getAutoCommit()) {
            connection.commit();
        }
    }

    /** Pool failures surface as {@link SQLException}, so callers treat them like any other database outage. */
    private final class ShardDataSource extends AbstractDataSource {
        private final Supplier<RegistrySnapshot.PhysicalShard> target;
        private final Supplier<ShardPools> from;

        private ShardDataSource(Supplier<RegistrySnapshot.PhysicalShard> target, Supplier<ShardPools> from) {
            this.target = target;
            this.from = from;
        }

        @Override
        public Connection getConnection() throws SQLException {
            Connection connection = null;
            try {
                RegistrySnapshot.PhysicalShard shard = target.get();
                connection = from.get().connection(shard);
                verifyIdentity(connection, shard);
                if (primaryShard != null) {
                    markRouted(connection);
                }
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
