package com.zangar.homeservices.boundaries;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.FlywayException;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.junit.jupiter.api.condition.DisabledIfEnvironmentVariable;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * A migration that cannot get its lock (the realistic failure on a database in use) leaves nothing of itself behind,
 * keeps the versions before it, and the same run succeeds once the lock is gone. Ordered: one upgrade of a seeded V89.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class MigrationRecoveryTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");

    @BeforeAll
    static void seed() throws Exception {
        PG.start();
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
        }
        flyway("89");
        try (var in = MigrationRecoveryTest.class.getResourceAsStream("/city-key/seed.sql");
                var c = connection(); var s = c.createStatement()) {
            s.execute(new String(in.readAllBytes(), StandardCharsets.UTF_8).replace("${n}", "1"));
        }
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void aLockedTableStopsTheFirstPendingMigrationAndNothingChanges() throws Exception {
        String keys = foreignKeys();
        String orders = orders();
        try (var holder = lock("business_application IN ACCESS SHARE MODE")) {
            assertThatThrownBy(() -> flyway("103")).isInstanceOf(FlywayException.class).hasMessageContaining("lock timeout");
        }
        assertThat(applied()).isEqualTo("89");
        assertThat(foreignKeys()).isEqualTo(keys);
        assertThat(orders()).isEqualTo(orders);
    }

    @Test @Order(2)
    void aFailureInTheMiddleKeepsEarlierVersionsAndRollsBackTheFailedOne() throws Exception {
        // Only V100 (the city move triggers) needs this table; a writer keeps it from being taken.
        try (var holder = lock("specialist_location IN ROW EXCLUSIVE MODE")) {
            assertThatThrownBy(() -> flyway("103")).isInstanceOf(FlywayException.class).hasMessageContaining("lock timeout");
        }
        assertThat(applied()).isEqualTo("96");
        assertThat(text("SELECT count(*) FROM pg_proc WHERE proname IN ('city_move_guard', 'city_move_catalog')")).isEqualTo("0");
        assertThat(text("SELECT count(*) FROM flyway_schema_history WHERE NOT success")).isEqualTo("0");
    }

    @Test @Order(3)
    void theSameRunFinishesOnceTheLockIsGone() throws Exception {
        String orders = orders();
        flyway("103");
        assertThat(applied()).isEqualTo("103");
        assertThat(orders()).isEqualTo(orders);
        assertThat(text("SELECT count(*) FROM pg_index WHERE NOT indisvalid")).isEqualTo("0");
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target)
                // As in application.yml: V88 builds indexes concurrently and would wait for Flyway's own transactional lock.
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    static Connection connection() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig");
    }

    static Connection lock(String table) throws SQLException {
        var c = connection();
        c.setAutoCommit(false);
        try (var s = c.createStatement()) {
            s.execute("LOCK TABLE " + table);
        }
        return c;
    }

    static String text(String sql) throws SQLException {
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }

    static String applied() throws SQLException {
        return text("SELECT version FROM flyway_schema_history WHERE success ORDER BY installed_rank DESC LIMIT 1");
    }

    static String foreignKeys() throws SQLException {
        return text("SELECT string_agg(conname, ',' ORDER BY conname) FROM pg_constraint WHERE contype = 'f'");
    }

    static String orders() throws SQLException {
        return text("SELECT count(*) || ':' || md5(coalesce(string_agg((to_jsonb(b) - 'city_id')::text, ';' ORDER BY b.id), '')) "
                + "FROM booking_request b");
    }
}
