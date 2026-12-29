package com.zangar.beauty.boundaries;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.junit.jupiter.api.condition.DisabledIfEnvironmentVariable;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * Upgrade of a seeded V15 database to V16 (the cross-boundary foreign key removed), the previous release on the upgraded
 * schema, the orphan check and the documented restore. Ordered: the tests build on each other.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class CrossBoundaryMigrationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    static final String REMOVED = "notification_outbox_device_id_fkey";
    static final List<String> TABLES = List.of("notification_device", "notification_outbox");
    static final String ID = "00000001-0000-0000-0000-0000000000";

    static Map<String, String> constraintsBefore;
    static Map<String, String> dataBefore;

    @BeforeAll
    static void upgrade() throws Exception {
        PG.start();
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN NOINHERIT PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
        }
        flyway("15");
        try (var in = CrossBoundaryMigrationTest.class.getResourceAsStream("/city-key/seed.sql")) {
            migrator(new String(in.readAllBytes(), StandardCharsets.UTF_8).replace("${n}", "1"));
        }
        constraintsBefore = foreignKeys();
        dataBefore = data();
        flyway("16");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void onlyTheDeviceKeyIsRemovedAndNoRowChanges() throws Exception {
        var kept = new TreeMap<>(constraintsBefore);
        assertThat(kept.remove(REMOVED)).isNotNull();
        assertThat(foreignKeys()).isEqualTo(kept);
        assertThat(data()).isEqualTo(dataBefore);
        assertThat(orphans()).isEmpty();
    }

    @Test @Order(2)
    void previousReleaseDeviceRemovalStillRemovesItsDeliveries() throws Exception {
        migrator(Files.readString(Path.of("src/main/resources/ops/runtime-grants.sql")).replace(":runtime_role", "svc_app"));
        assertThat(text("SELECT count(*) FROM notification_outbox WHERE subject = 'client-1'")).isNotEqualTo("0");
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), "svc_app", "app"); var s = c.createStatement()) {
            s.execute("DELETE FROM notification_device WHERE subject = 'client-1'");
            assertThatThrownBy(() -> s.execute("SELECT * FROM cross_boundary_orphans()"))
                    .isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("42501"));
        }
        assertThat(text("SELECT count(*) FROM notification_outbox WHERE subject = 'client-1'")).isEqualTo("0");
    }

    @Test @Order(3)
    void orphansAreDetectedAndBlockTheRestore() throws Exception {
        migrator("INSERT INTO notification_outbox (event_key, action, appointment_id, device_id, subject, app) "
                + "VALUES ('orphan', 'confirm', '" + ID + "04', '" + ID + "ff', 'orphan', 'client')");
        assertThat(orphans()).containsExactly("notification_outbox.device_id=1");
        assertThatThrownBy(CrossBoundaryMigrationTest::restore).hasMessageContaining("resolve the rows");
        assertThat(foreignKeys()).doesNotContainKey(REMOVED);
        // Removes only the row this test added.
        migrator("DELETE FROM notification_outbox WHERE subject = 'orphan'");
    }

    @Test @Order(4)
    void restoreScriptBringsBackTheExactConstraint() throws Exception {
        restore();
        assertThat(foreignKeys()).isEqualTo(constraintsBefore);
    }

    /** The statements of the ops script, one at a time, as psql runs them. */
    static void restore() throws Exception {
        String script = Files.readString(Path.of("src/main/resources/ops/restore-cross-boundary-foreign-keys.sql"))
                .replaceAll("(?m)^--.*$", "");
        try (var c = connection(); var s = c.createStatement()) {
            var statements = java.util.regex.Pattern.compile("(?s)\\s*(DO \\$\\$.*?\\$\\$|[^;]+);").matcher(script);
            while (statements.find()) s.execute(statements.group(1));
        }
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target)
                // As in application.yml: V88 builds indexes concurrently and would wait for Flyway's own transactional lock.
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    static Connection connection() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig");
    }

    static void migrator(String sql) throws SQLException {
        try (var c = connection(); var s = c.createStatement()) {
            s.execute(sql);
        }
    }

    static String text(String sql) throws SQLException {
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }

    static Map<String, String> foreignKeys() throws SQLException {
        var out = new TreeMap<String, String>();
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(
                "SELECT conname, conrelid::regclass || ' ' || pg_get_constraintdef(oid) || ' ' || convalidated "
                        + "FROM pg_constraint WHERE contype = 'f' AND conparentid = 0")) {
            while (rs.next()) out.put(rs.getString(1), rs.getString(2));
        }
        return out;
    }

    static Map<String, String> data() throws SQLException {
        var out = new TreeMap<String, String>();
        for (String table : TABLES) {
            out.put(table, text("SELECT count(*) || ':' || md5(coalesce(string_agg(t::text, ';' ORDER BY t::text), '')) FROM "
                    + table + " t"));
        }
        return out;
    }

    static List<String> orphans() throws SQLException {
        var out = new ArrayList<String>();
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(
                "SELECT child || '.' || ref_column || '=' || orphans FROM cross_boundary_orphans() WHERE orphans > 0 ORDER BY 1")) {
            while (rs.next()) out.add(rs.getString(1));
        }
        return out;
    }
}
