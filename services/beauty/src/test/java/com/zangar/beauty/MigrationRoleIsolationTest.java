package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.PostgreSQLContainer;

/** Proves runtime-role least privilege against real PostgreSQL: DML only, no DDL, no Flyway history access. */
class MigrationRoleIsolationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:16");
    static String url;

    static Connection as(String user, String pass) throws SQLException {
        return DriverManager.getConnection(url, user, pass);
    }

    @BeforeAll
    static void setup() throws Exception {
        PG.start();
        url = PG.getJdbcUrl();
        try (Connection c = as(PG.getUsername(), PG.getPassword()); Statement s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("REVOKE ALL ON SCHEMA public FROM PUBLIC");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
            s.execute("GRANT USAGE ON SCHEMA public TO svc_app");
            s.execute("REVOKE ALL ON DATABASE " + PG.getDatabaseName() + " FROM PUBLIC");
            s.execute("GRANT CONNECT ON DATABASE " + PG.getDatabaseName() + " TO svc_migrator, svc_app");
        }
        Flyway.configure().dataSource(url, "svc_migrator", "mig").load().migrate();
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement()) {
            // Explicit grants; never default privileges. History table is intentionally not granted.
            s.execute("GRANT SELECT, INSERT, UPDATE, DELETE ON service_metadata TO svc_app");
        }
    }

    @Test void runtimeRoleHasDmlOnOwnTable() throws Exception {
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement()) {
            s.execute("INSERT INTO service_metadata(id) VALUES (1)");
            s.execute("UPDATE service_metadata SET id = 1 WHERE id = 1");
            s.execute("DELETE FROM service_metadata WHERE id = 1");
        }
    }

    @Test void runtimeRoleCannotRunDdl() throws Exception {
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement()) {
            assertThatThrownBy(() -> s.execute("CREATE TABLE evil(id int)")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("ALTER TABLE service_metadata ADD COLUMN x int")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("DROP TABLE service_metadata")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("TRUNCATE service_metadata")).isInstanceOf(SQLException.class);
        }
    }

    @Test void runtimeRoleCannotReadOrModifyFlywayHistory() throws Exception {
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement()) {
            assertThatThrownBy(() -> s.execute("SELECT * FROM flyway_schema_history")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("DELETE FROM flyway_schema_history")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("UPDATE flyway_schema_history SET success = false")).isInstanceOf(SQLException.class);
        }
    }

    @Test void migrationHistoryExistsForMigrator() throws Exception {
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement();
             var rs = s.executeQuery("SELECT count(*) FROM flyway_schema_history WHERE success")) {
            rs.next();
            assertThat(rs.getInt(1)).isGreaterThanOrEqualTo(1);
        }
    }

    @Test void newMigrationDoesNotWidenRuntimeAccess() throws Exception {
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement()) {
            s.execute("CREATE TABLE later_table(id int)"); // simulates a later migration without explicit grant
        }
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement()) {
            assertThatThrownBy(() -> s.execute("SELECT * FROM later_table")).isInstanceOf(SQLException.class);
        }
    }
}
