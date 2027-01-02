package com.zangar.homeservices;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.PostgreSQLContainer;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Proves runtime-role least privilege against real PostgreSQL: DML only, no DDL, no Flyway history access. */
class MigrationRoleIsolationTest {
    static final PostgreSQLContainer<?> PG = IntegrationBase.EXTERNAL_URL == null ? new PostgreSQLContainer<>("postgres:17") : null;
    static String url;
    static String adminUser;
    static String adminPassword;
    static String dbName;

    static Connection as(String user, String pass) throws SQLException {
        return DriverManager.getConnection(url, user, pass);
    }

    @BeforeAll
    static void setup() throws Exception {
        if (PG != null) PG.start();
        // External mode needs a dedicated, empty database and roles that do not exist yet (they are created below).
        String isolationUrl = System.getenv("ZANGAR_TEST_ISOLATION_DB_URL");
        org.junit.jupiter.api.Assumptions.assumeTrue(PG != null || isolationUrl != null,
                "needs Testcontainers or ZANGAR_TEST_ISOLATION_DB_URL (dedicated empty database)");
        url = PG != null ? PG.getJdbcUrl() : isolationUrl;
        adminUser = PG != null ? PG.getUsername() : System.getenv("ZANGAR_TEST_DB_USER");
        adminPassword = PG != null ? PG.getPassword() : System.getenv("ZANGAR_TEST_DB_PASSWORD");
        dbName = PG != null ? PG.getDatabaseName() : url.substring(url.lastIndexOf('/') + 1);
        try (Connection c = as(adminUser, adminPassword); Statement s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN PASSWORD 'app'");
            s.execute("REVOKE ALL ON SCHEMA public FROM PUBLIC");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
            s.execute("GRANT USAGE ON SCHEMA public TO svc_app");
            s.execute("REVOKE ALL ON DATABASE " + dbName + " FROM PUBLIC");
            s.execute("GRANT CONNECT ON DATABASE " + dbName + " TO svc_migrator, svc_app");
        }
        Flyway.configure().dataSource(url, "svc_migrator", "mig")
                .configuration(java.util.Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement()) {
            // Explicit grants; never default privileges. History table is intentionally not granted.
            s.execute("GRANT SELECT, INSERT, UPDATE, DELETE ON service_metadata TO svc_app");
            // The shipped runtime grants (ops/runtime-grants.sql), exactly as the provisioning role applies them.
            String grants = new String(MigrationRoleIsolationTest.class.getResourceAsStream("/ops/runtime-grants.sql").readAllBytes())
                    .replace(":runtime_role", "svc_app");
            for (String line : grants.split("\n")) if (!line.startsWith("--") && !line.isBlank()) s.execute(line);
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

    @Test void catalogMigrationExtendsExistingCategoriesForTheRuntimeRole() throws Exception {
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement();
             var rs = s.executeQuery("SELECT success FROM flyway_schema_history WHERE version = '15'")) {
            assertThat(rs.next()).isTrue();
            assertThat(rs.getBoolean(1)).isTrue();
        }
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement();
             var rs = s.executeQuery("SELECT slug, description_ru, show_on_home, image_key FROM service_category "
                     + "WHERE id = '3f1c0001-0000-4000-8000-000000000002'")) {
            assertThat(rs.next()).isTrue();
            assertThat(rs.getString("slug")).isEqualTo("plumbing");
            assertThat(rs.getString("description_ru")).isEqualTo("Установка, замена и ремонт сантехники");
            assertThat(rs.getBoolean("show_on_home")).isTrue();
            assertThat(rs.getString("image_key")).isNull();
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

    @Test void runtimeRoleHasOnlyTheGrantedDmlOnBookingTables() throws Exception {
        try (Connection c = as("svc_app", "app"); Statement s = c.createStatement()) {
            s.execute("INSERT INTO partner(id, name) VALUES ('00000000-0000-0000-0000-000000000001', 'p')");
            s.execute("UPDATE partner SET name = 'q' WHERE id = '00000000-0000-0000-0000-000000000001'");
            s.execute("SELECT count(*) FROM booking_request");
            // bookings are never deleted by the service: no DELETE grant
            assertThatThrownBy(() -> s.execute("DELETE FROM booking_request")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("DELETE FROM partner")).isInstanceOf(SQLException.class);
            assertThatThrownBy(() -> s.execute("CREATE INDEX x ON booking_request(status)")).isInstanceOf(SQLException.class);
        }
    }

    /** A migration that adds a table without a runtime grant passes every superuser test and fails only when deployed. */
    @Test void everyServiceTableIsReadableByTheRuntimeRole() throws Exception {
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement();
             // by oid, so the planner cannot evaluate the privilege check on catalog rows outside the filter
             var rs = s.executeQuery("SELECT t.relname FROM pg_class t WHERE t.relnamespace = 'public'::regnamespace AND t.relkind IN ('r', 'p') AND NOT t.relispartition "
                     + "AND t.relname NOT IN ('flyway_schema_history', 'service_metadata', 'later_table') "
                     + "AND NOT has_table_privilege('svc_app', t.oid, 'SELECT') ORDER BY 1")) {
            var missing = new java.util.ArrayList<String>();
            while (rs.next()) missing.add(rs.getString(1));
            assertThat(missing).as("tables without a grant in ops/runtime-grants.sql").isEmpty();
        }
    }

    /** A write the code performs without the grant passes every superuser test and answers 500 when deployed. */
    @Test void everyTableTheCodeWritesIsWritableByTheRuntimeRole() throws Exception {
        var writes = java.util.Map.of(
                "INSERT", java.util.regex.Pattern.compile("\\bINSERT INTO\\s+([a-z_0-9]+)"),
                "UPDATE", java.util.regex.Pattern.compile("\\bUPDATE\\s+([a-z_0-9]+)\\s+(?:[a-z]{1,3}\\s+)?SET\\b"),
                "DELETE", java.util.regex.Pattern.compile("\\bDELETE FROM\\s+([a-z_0-9]+)"));
        var needed = new java.util.TreeSet<String>();
        try (var files = java.nio.file.Files.walk(java.nio.file.Path.of("src/main/java"))) {
            for (var file : files.filter(f -> f.toString().endsWith(".java")).toList()) {
                String source = java.nio.file.Files.readString(file);
                writes.forEach((privilege, pattern) -> pattern.matcher(source).results()
                        .forEach(m -> needed.add(m.group(1) + " " + privilege)));
            }
        }
        assertThat(needed).contains("city UPDATE", "home_banner UPDATE");
        var missing = new java.util.ArrayList<String>();
        try (Connection c = as("svc_migrator", "mig"); var q = c.prepareStatement("SELECT to_regclass(?) IS NOT NULL "
                + "AND NOT (has_table_privilege('svc_app', to_regclass(?), ?) OR (? <> 'DELETE' "
                + "AND has_any_column_privilege('svc_app', to_regclass(?), ?)))")) {
            for (String write : needed) {
                String table = write.split(" ")[0], privilege = write.split(" ")[1];
                q.setString(1, table);
                q.setString(2, table);
                q.setString(3, privilege);
                q.setString(4, privilege);
                q.setString(5, table);
                q.setString(6, privilege);
                try (var rs = q.executeQuery()) {
                    rs.next();
                    if (rs.getBoolean(1)) missing.add(write);
                }
            }
        }
        assertThat(missing).as("writes without a grant in ops/runtime-grants.sql").isEmpty();
    }

    @Test void everySerialColumnOfAnInsertableTableHasSequenceUsage() throws Exception {
        try (Connection c = as("svc_migrator", "mig"); Statement s = c.createStatement();
             var rs = s.executeQuery("SELECT d.refobjid::regclass::text || ' -> ' || seq.relname FROM pg_depend d "
                     + "JOIN pg_class seq ON seq.oid = d.objid AND seq.relkind = 'S' "
                     + "WHERE d.deptype = 'a' AND has_table_privilege('svc_app', d.refobjid, 'INSERT') "
                     + "AND CASE WHEN seq.relkind = 'S' THEN NOT has_sequence_privilege('svc_app', seq.oid, 'USAGE') ELSE false END ORDER BY 1")) {
            var missing = new java.util.ArrayList<String>();
            while (rs.next()) missing.add(rs.getString(1));
            assertThat(missing).as("sequences without USAGE in ops/runtime-grants.sql").isEmpty();
        }
    }
}
