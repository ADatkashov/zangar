package com.zangar.dbrouting;

import com.zangar.dbrouting.admin.RouteAdmin;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.migration.MigrationOrchestrator;
import com.zangar.dbrouting.migration.MigrationTarget;
import com.zangar.dbrouting.migration.TargetReport;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySource;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.RoutedExecutor;
import com.zangar.dbrouting.routing.RoutingDataSource;
import com.zangar.dbrouting.routing.ShardPools;
import com.zangar.dbrouting.routing.ShardRouter;
import java.time.Clock;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import javax.sql.DataSource;
import org.postgresql.ds.PGSimpleDataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Five independent PostgreSQL servers: platform, two home shards, two beauty shards. */
public final class Cluster {
    public static final Map<String, String> DOMAIN_LOCATIONS = Map.of(
            "home", "classpath:db/migration/fixture-home", "beauty", "classpath:db/migration/fixture-beauty");
    public static final String APP_PASSWORD = "app-" + UUID.randomUUID();
    public static final SecretResolver SECRETS =
            SecretResolver.from(Map.of("APP_USER", "app", "APP_PASSWORD", APP_PASSWORD)::get);
    public static final TablePlan HOME_PLAN = new TablePlan("home", List.of(
            new TablePlan.Table("booking", "city_id = ?"),
            new TablePlan.Table("booking_line", "booking_id IN (SELECT id FROM booking WHERE city_id = ?)")));

    public record Shard(String name, String domain, PostgreSQLContainer container, UUID physicalId,
                        UUID logicalId) {
        public DataSource admin() { return Cluster.dataSource(container, container.getDatabaseName()); }

        public JdbcTemplate sql() { return new JdbcTemplate(admin()); }
    }

    private static Cluster instance;

    public final PostgreSQLContainer platformContainer = container();
    public final DataSource platform;
    public final JdbcTemplate platformSql;
    public final Map<String, Shard> shards = new LinkedHashMap<>();
    public final ShardConnector connector;
    public final RouteAdmin admin;
    private final UUID region = UUID.randomUUID();

    public static synchronized Cluster get() {
        if (instance == null) {
            instance = new Cluster();
        }
        return instance;
    }

    private static PostgreSQLContainer container() {
        PostgreSQLContainer container = new PostgreSQLContainer("postgres:17");
        container.start();
        return container;
    }

    public static DataSource dataSource(PostgreSQLContainer container, String database) {
        PGSimpleDataSource source = new PGSimpleDataSource();
        source.setUrl("jdbc:postgresql://" + container.getHost() + ":" + container.getMappedPort(5432) + "/" + database);
        source.setUser(container.getUsername());
        source.setPassword(container.getPassword());
        source.setConnectTimeout(3);
        source.setLoginTimeout(3);
        source.setSocketTimeout(30);
        return source;
    }

    private Cluster() {
        List<PostgreSQLContainer> containers = new ArrayList<>();
        List.of("home-1", "home-2", "beauty-1", "beauty-2").forEach(name -> containers.add(container()));
        platform = dataSource(platformContainer, platformContainer.getDatabaseName());
        platformSql = new JdbcTemplate(platform);

        int index = 0;
        for (String name : List.of("home-1", "home-2", "beauty-1", "beauty-2")) {
            shards.put(name, new Shard(name, name.substring(0, name.indexOf('-')), containers.get(index++),
                    UUID.randomUUID(), UUID.randomUUID()));
        }
        List<MigrationTarget> targets = new ArrayList<>();
        targets.add(MigrationTarget.platform("platform", platformContainer.getJdbcUrl(), platform));
        shards.values().forEach(s -> targets.add(MigrationTarget.shard(s.name(), s.domain(),
                s.container().getJdbcUrl(), s.admin())));
        List<TargetReport> reports = new MigrationOrchestrator(DOMAIN_LOCATIONS).migrate(targets);
        if (reports.stream().anyMatch(r -> r.status() != TargetReport.Status.APPLIED)) {
            throw new IllegalStateException(reports.toString());
        }

        UUID country = UUID.randomUUID();
        platformSql.update("INSERT INTO country VALUES (?, 'KZ', 'Kazakhstan')", country);
        platformSql.update("INSERT INTO region VALUES (?, ?, 'test', 'Test region')", region, country);
        Map<String, UUID> databases = new LinkedHashMap<>();
        for (String domain : List.of("home", "beauty")) {
            databases.put(domain, UUID.randomUUID());
            platformSql.update("INSERT INTO business_domain VALUES (?, ?)", domain, domain);
            platformSql.update("INSERT INTO domain_database VALUES (?, ?, 'main')", databases.get(domain), domain);
        }
        for (Shard s : shards.values()) {
            platformSql.update("INSERT INTO physical_shard (id, domain_database_id, domain_code, code, jdbc_url,"
                            + " username_secret_ref, password_secret_ref) VALUES (?, ?, ?, ?, ?, 'env:APP_USER',"
                            + " 'env:APP_PASSWORD')", s.physicalId(), databases.get(s.domain()), s.domain(), s.name(),
                    "jdbc:postgresql://" + s.container().getHost() + ":" + s.container().getMappedPort(5432) + "/"
                            + s.container().getDatabaseName());
            platformSql.update("INSERT INTO logical_shard VALUES (?, ?, ?, ?)", s.logicalId(), s.domain(),
                    s.name() + "-l1", s.physicalId());
            grantRuntimeRole(s);
        }
        connector = physical -> shards.get(physical.code()).admin();
        admin = new RouteAdmin(platform, connector);
    }

    /** The runtime role cannot change fences; it only passes through them. */
    private static void grantRuntimeRole(Shard shard) {
        JdbcTemplate sql = shard.sql();
        sql.execute("CREATE ROLE app LOGIN PASSWORD '" + APP_PASSWORD + "'");
        sql.execute("GRANT USAGE ON SCHEMA public TO app");
        String tables = shard.domain().equals("home") ? "booking, booking_line" : "appointment";
        sql.execute("GRANT SELECT, INSERT, UPDATE, DELETE ON " + tables + ", event_outbox, event_inbox TO app");
        sql.execute("GRANT SELECT ON route_fence, zr_database_identity TO app");
    }

    public Shard shard(String name) {
        return shards.get(name);
    }

    /** A new city per test keeps tests independent on the shared servers. */
    public UUID newCity() {
        UUID id = UUID.randomUUID();
        String slug = "t-" + id.toString().replaceAll("[^a-z]", "") + "x";
        platformSql.update("INSERT INTO city (id, region_id, slug, name) VALUES (?, ?, ?, 'Test')", id, region,
                slug.length() > 40 ? slug.substring(0, 40) : slug);
        return id;
    }

    public RouteKey newRoute(String shardName) {
        Shard shard = shard(shardName);
        UUID city = newCity();
        admin.assignRoute(shard.domain(), city, shard.logicalId());
        return new RouteKey(shard.domain(), city);
    }

    public long routingVersion(RouteKey key) {
        return platformSql.queryForObject("SELECT routing_version FROM domain_city_route WHERE domain_code = ? "
                + "AND city_id = ?", Long.class, key.domain(), key.cityId());
    }

    public int count(String shardName, String table, UUID city) {
        return shard(shardName).sql().queryForObject("SELECT count(*) FROM " + table + " WHERE city_id = ?",
                Integer.class, city);
    }

    /** One "service instance": its own registry cache, pools and executor. */
    public static final class Instance implements AutoCloseable {
        public final CachedRegistry registry;
        public final ShardRouter router;
        public final ShardPools pools;
        public final RoutingDataSource dataSource;
        public final RoutedExecutor executor;
        public final JdbcTemplate jdbc;

        public Instance(RegistrySource source, Duration ttl, Duration maxStale, Clock clock) {
            registry = new CachedRegistry(source, ttl, maxStale, clock);
            router = new ShardRouter(registry);
            pools = new ShardPools(SECRETS, new ShardPools.Settings(Duration.ofSeconds(2), Duration.ofSeconds(10),
                    Duration.ofMillis(500)), Clock.systemUTC());
            dataSource = new RoutingDataSource(pools);
            executor = new RoutedExecutor(router, dataSource);
            jdbc = new JdbcTemplate(dataSource);
        }

        public UUID book(RouteKey key, String note) {
            UUID id = UUID.randomUUID();
            return executor.write(key, () -> {
                jdbc.update("INSERT INTO booking (id, city_id, note, amount, meta) VALUES (?, ?, ?, 10.50,"
                        + " '{\"a\": null}')", id, key.cityId(), note);
                jdbc.update("INSERT INTO booking_line VALUES (?, ?, ?, '{x,\"y z\"}')", UUID.randomUUID(), id,
                        key.cityId());
                return id;
            });
        }

        @Override
        public void close() {
            pools.close();
        }
    }

    /** An instance whose cache never expires by itself, to exercise stale routes. */
    public Instance instance() {
        return new Instance(new JdbcRegistrySource(platform), Duration.ofHours(1), Duration.ofHours(2),
                Clock.systemUTC());
    }

    public static void pause(PostgreSQLContainer container) {
        container.getDockerClient().pauseContainerCmd(container.getContainerId()).exec();
    }

    public static void unpause(PostgreSQLContainer container) {
        container.getDockerClient().unpauseContainerCmd(container.getContainerId()).exec();
    }
}
