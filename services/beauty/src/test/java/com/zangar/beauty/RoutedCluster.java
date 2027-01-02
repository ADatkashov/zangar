package com.zangar.beauty;

import com.zangar.dbrouting.admin.RouteAdmin;
import com.zangar.dbrouting.domain.ShardInfrastructure;
import com.zangar.dbrouting.migration.MigrationOrchestrator;
import com.zangar.dbrouting.migration.MigrationTarget;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.ShardState;
import com.zangar.dbrouting.registry.SnapshotCodec;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.sql.SQLException;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import javax.sql.DataSource;
import org.flywaydb.core.Flyway;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.testcontainers.postgresql.PostgreSQLContainer;

/**
 * Two independent PostgreSQL servers: the platform registry and the beauty shard. The shard is prepared in the
 * deployment order (domain migrations, shard infrastructure, route assignment, runtime grants, signed export).
 */
final class RoutedCluster {
    static final String SIGNING_KEY = "test-" + UUID.randomUUID();
    static final String RUNTIME_USER = "beauty_app";
    static final String RUNTIME_PASSWORD = "app-" + UUID.randomUUID();

    final PostgreSQLContainer platformServer = start();
    final PostgreSQLContainer shardServer = start();
    final DataSource platform = dataSource(platformServer);
    final DataSource owner = dataSource(shardServer);
    final JdbcTemplate sql = new JdbcTemplate(owner);
    final RouteAdmin admin = new RouteAdmin(platform, shard -> owner);
    final Path snapshot;

    private final UUID logicalShard = UUID.randomUUID();
    private final UUID region = UUID.randomUUID();

    RoutedCluster(String... cities) {
        try {
            snapshot = Files.createTempDirectory("routing").resolve("snapshot.json");
            prepare(owner);
            register();
            for (String city : cities) {
                assign(city);
            }
            grantRuntimeRole(owner);
            export(Instant.now().plus(Duration.ofHours(1)));
        } catch (IOException | SQLException e) {
            throw new IllegalStateException(e);
        }
    }

    private static void prepare(DataSource shard) {
        Flyway.configure().dataSource(shard).locations("classpath:db/migration")
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false"))
                .load().migrate();
        ShardInfrastructure.install(shard, "beauty");
    }

    /** A second beauty shard on its own server, prepared like the first and registered with one logical shard. */
    SecondShard addSecondShard() {
        PostgreSQLContainer server = start();
        DataSource second = dataSource(server);
        prepare(second);
        try {
            grantRuntimeRole(second);
        } catch (IOException | SQLException e) {
            throw new IllegalStateException(e);
        }
        JdbcTemplate registry = new JdbcTemplate(platform);
        UUID physical = UUID.randomUUID();
        UUID logical = UUID.randomUUID();
        registry.update("INSERT INTO physical_shard (id, domain_database_id, domain_code, code, jdbc_url,"
                + " username_secret_ref, password_secret_ref) SELECT ?, id, 'beauty', 'beauty-2', ?,"
                + " 'env:TEST_SHARD_USER', 'env:TEST_SHARD_PASSWORD' FROM domain_database WHERE domain_code = 'beauty'",
                physical, server.getJdbcUrl().split("\\?")[0]);
        registry.update("INSERT INTO logical_shard VALUES (?, 'beauty', 'beauty-2-l1', ?)", logical, physical);
        return new SecondShard(server, second, logical);
    }

    record SecondShard(PostgreSQLContainer server, DataSource owner, UUID logicalShard) { }

    private static PostgreSQLContainer start() {
        PostgreSQLContainer server = new PostgreSQLContainer("postgres:17");
        server.start();
        return server;
    }

    private static DataSource dataSource(PostgreSQLContainer server) {
        return new DriverManagerDataSource(server.getJdbcUrl(), server.getUsername(), server.getPassword());
    }

    private void register() {
        var reports = new MigrationOrchestrator(java.util.Map.of())
                .migrate(java.util.List.of(MigrationTarget.platform("platform", platformServer.getJdbcUrl(), platform)));
        if (reports.getFirst().error() != null) {
            throw new IllegalStateException(reports.toString());
        }
        JdbcTemplate registry = new JdbcTemplate(platform);
        UUID country = UUID.randomUUID();
        UUID database = UUID.randomUUID();
        UUID physical = UUID.randomUUID();
        registry.update("INSERT INTO country VALUES (?, 'KZ', 'Kazakhstan')", country);
        registry.update("INSERT INTO region VALUES (?, ?, 'test', 'Test region')", region, country);
        registry.update("INSERT INTO business_domain VALUES ('beauty', 'beauty')");
        registry.update("INSERT INTO domain_database VALUES (?, 'beauty', 'main')", database);
        registry.update("INSERT INTO physical_shard (id, domain_database_id, domain_code, code, jdbc_url,"
                + " username_secret_ref, password_secret_ref) VALUES (?, ?, 'beauty', 'beauty-1', ?, 'env:TEST_SHARD_USER',"
                + " 'env:TEST_SHARD_PASSWORD')", physical, database, shardServer.getJdbcUrl().split("\\?")[0]);
        registry.update("INSERT INTO logical_shard VALUES (?, 'beauty', 'beauty-1-l1', ?)", logicalShard, physical);
    }

    private void assign(String slug) {
        new JdbcTemplate(platform).update("INSERT INTO city (id, region_id, slug, name) VALUES (?, ?, ?, ?)",
                CityIds.of(slug), region, slug, slug);
        admin.assignRoute("beauty", CityIds.of(slug), logicalShard);
    }

    private static void grantRuntimeRole(DataSource shard) throws IOException, SQLException {
        String grants = Files.readString(Path.of("src/main/resources/ops/runtime-grants.sql"))
                .replace(":runtime_role", RUNTIME_USER);
        try (var connection = shard.getConnection(); var statement = connection.createStatement()) {
            statement.execute("CREATE ROLE " + RUNTIME_USER + " LOGIN NOINHERIT PASSWORD '" + RUNTIME_PASSWORD + "'");
            statement.execute(grants);
        }
    }

    void setRouteState(String city, ShardState state) {
        admin.setRouteState("beauty", CityIds.of(city), state);
    }

    void export(Instant expiresAt) {
        var full = new JdbcRegistrySource(platform).load();
        publish(new SnapshotCodec(SIGNING_KEY).encode(SnapshotCodec.forDomain(full, "beauty").expiringAt(expiresAt)));
    }

    void publish(String document) {
        try {
            Path temporary = snapshot.resolveSibling("snapshot.tmp");
            Files.writeString(temporary, document);
            Files.move(temporary, snapshot, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    String document() {
        try {
            return Files.readString(snapshot);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }
}
