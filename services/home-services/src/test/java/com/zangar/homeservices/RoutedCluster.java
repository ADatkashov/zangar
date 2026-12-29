package com.zangar.homeservices;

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
 * Two independent PostgreSQL servers: the platform registry and the home shard. The shard is prepared in the
 * deployment order (domain migrations, shard infrastructure, route assignment, runtime grants, signed export).
 */
final class RoutedCluster {
    static final String SIGNING_KEY = "test-" + UUID.randomUUID();
    static final String RUNTIME_USER = "home_services_app";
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
        ShardInfrastructure.install(shard, "home");
    }

    /** A second home shard on its own server, prepared like the first and registered with one logical shard. */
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
                + " username_secret_ref, password_secret_ref) SELECT ?, id, 'home', 'home-2', ?,"
                + " 'env:TEST_SHARD_USER', 'env:TEST_SHARD_PASSWORD' FROM domain_database WHERE domain_code = 'home'",
                physical, server.getJdbcUrl().split("\\?")[0]);
        registry.update("INSERT INTO logical_shard VALUES (?, 'home', 'home-2-l1', ?)", logical, physical);
        return new SecondShard(server, second, logical);
    }

    record SecondShard(PostgreSQLContainer server, DataSource owner, UUID logicalShard) { }

    UUID firstLogicalShard() {
        return logicalShard;
    }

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
        registry.update("INSERT INTO business_domain VALUES ('home', 'home')");
        registry.update("INSERT INTO domain_database VALUES (?, 'home', 'main')", database);
        registry.update("INSERT INTO physical_shard (id, domain_database_id, domain_code, code, jdbc_url,"
                + " username_secret_ref, password_secret_ref) VALUES (?, ?, 'home', 'home-1', ?, 'env:TEST_SHARD_USER',"
                + " 'env:TEST_SHARD_PASSWORD')", physical, database, shardServer.getJdbcUrl().split("\\?")[0]);
        registry.update("INSERT INTO logical_shard VALUES (?, 'home', 'home-1-l1', ?)", logicalShard, physical);
    }

    private void assign(String slug) {
        new JdbcTemplate(platform).update("INSERT INTO city (id, region_id, slug, name) VALUES (?, ?, ?, ?)",
                CityIds.of(slug), region, slug, slug);
        admin.assignRoute("home", CityIds.of(slug), logicalShard);
    }

    private static void grantRuntimeRole(DataSource shard) throws IOException, SQLException {
        String grants = Files.readString(Path.of("src/main/resources/ops/runtime-grants.sql"))
                .replace(":runtime_role", RUNTIME_USER);
        try (var connection = shard.getConnection(); var statement = connection.createStatement()) {
            statement.execute("CREATE ROLE " + RUNTIME_USER + " LOGIN NOINHERIT PASSWORD '" + RUNTIME_PASSWORD + "'");
            statement.execute(grants);
            // As ops/bootstrap-role.sql: the runtime login has no TEMP privilege.
            statement.execute("DO $$ BEGIN EXECUTE format('REVOKE ALL ON DATABASE %I FROM PUBLIC', "
                    + "current_database()); EXECUTE format('GRANT CONNECT ON DATABASE %I TO " + RUNTIME_USER
                    + "', current_database()); END $$");
        }
    }

    void setRouteState(String city, ShardState state) {
        admin.setRouteState("home", CityIds.of(city), state);
    }

    void export(Instant expiresAt) {
        var full = new JdbcRegistrySource(platform).load();
        publish(new SnapshotCodec(SIGNING_KEY).encode(SnapshotCodec.forDomain(full, "home").expiringAt(expiresAt)));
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
