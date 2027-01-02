package com.zangar.beauty.city;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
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
 * Upgrade of a seeded V13 database to V15 (city_id), with a non-superuser migration role and a DML-only runtime role.
 * Ordered: the tests build on each other.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class CityKeyMigrationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    /** UUID v3 of "zangar:city:almaty"; the same value every domain derives. */
    static final String ALMATY = java.util.UUID.nameUUIDFromBytes(
            "zangar:city:almaty".getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();

    @BeforeAll
    static void upgrade() throws Exception {
        PG.start();
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN NOINHERIT PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
        }
        flyway("13");
        migrator(seed(1));
        flyway("15");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void everyHistoricalRowGetsItsCity() throws Exception {
        assertThat(report("without_city")).isEmpty();
        assertThat(report("differs")).isEmpty();
        assertThat(number("SELECT count(*) FROM city_key_report() WHERE total = 0")).isZero();
        assertThat(number("SELECT count(*) FROM appointment_request WHERE city_id = '" + ALMATY + "'")).isOne();
    }

    @Test @Order(2)
    void previousReleaseWritesAsRuntimeRoleGetTheirCity() throws Exception {
        migrator(script("runtime-grants.sql"));
        try (var c = app(); var s = c.createStatement()) {
            s.execute(seed(2));
        }
        assertThat(report("without_city")).isEmpty();
        assertThat(report("differs")).isEmpty();
    }

    @Test @Order(3)
    void backfillIsOwnerOnlyAndRepeatableAndGuardsStayOn() throws Exception {
        assertThatThrownBy(() -> {
            try (var c = app(); var s = c.createStatement()) {
                s.execute("SELECT city_key_backfill()");
            }
        }).isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("42501"));
        assertThat(number("SELECT city_key_backfill()")).isZero();
        assertThatThrownBy(() -> migrator("UPDATE appointment_payment_event SET reason = 'x'")).isInstanceOf(SQLException.class);
    }

    /** Tables whose count in the given report column is not zero. */
    static Map<String, Long> report(String column) throws Exception {
        var out = new java.util.TreeMap<String, Long>();
        try (var c = migratorConnection(); var s = c.createStatement();
                var rs = s.executeQuery("SELECT table_name, " + column + " FROM city_key_report() WHERE " + column + " > 0")) {
            while (rs.next()) out.put(rs.getString(1), rs.getLong(2));
        }
        return out;
    }

    static String seed(int batch) throws Exception {
        try (var in = CityKeyMigrationTest.class.getResourceAsStream("/city-key/seed.sql")) {
            return new String(in.readAllBytes(), java.nio.charset.StandardCharsets.UTF_8).replace("${n}", String.valueOf(batch));
        }
    }

    static String script(String name) throws Exception {
        return java.nio.file.Files.readString(java.nio.file.Path.of("src/main/resources/ops/" + name)).replace(":runtime_role", "svc_app");
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target).load().migrate();
    }

    static Connection migratorConnection() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig");
    }

    static Connection app() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_app", "app");
    }

    static void migrator(String sql) throws SQLException {
        try (var c = migratorConnection(); var s = c.createStatement()) {
            s.execute(sql);
        }
    }

    static String text(String sql) throws SQLException {
        try (var c = migratorConnection(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }

    static long number(String sql) throws SQLException {
        return Long.parseLong(text(sql));
    }
}
