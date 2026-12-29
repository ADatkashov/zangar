package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.DriverManager;
import java.util.ArrayList;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * API tests connect as a superuser, so a missing sequence grant only shows up under the runtime role: an INSERT into a
 * bigserial table is denied. Every sequence behind a table the runtime role may insert into must be usable by it.
 */
class RuntimeSequenceGrantsTest {
    @Test
    void runtimeRoleCanDrawIdsForEveryTableItInsertsInto() throws Exception {
        try (var postgres = new PostgreSQLContainer<>("postgres:16")) {
            postgres.start();
            Flyway.configure().dataSource(postgres.getJdbcUrl(), postgres.getUsername(), postgres.getPassword()).load().migrate();
            try (var connection = DriverManager.getConnection(postgres.getJdbcUrl(), postgres.getUsername(), postgres.getPassword());
                 var statement = connection.createStatement()) {
                statement.execute("CREATE ROLE beauty_app NOLOGIN NOINHERIT");
                statement.execute(Files.readString(Path.of("src/main/resources/ops/runtime-grants.sql"))
                        .replace(":runtime_role", "beauty_app"));

                var denied = new ArrayList<String>();
                try (var rows = statement.executeQuery("""
                        SELECT c.relname || ' -> ' || s.relname
                        FROM pg_attrdef d
                        JOIN pg_class c ON c.oid = d.adrelid
                        JOIN pg_depend dep ON dep.classid = 'pg_attrdef'::regclass AND dep.objid = d.oid
                        JOIN pg_class s ON s.oid = dep.refobjid AND s.relkind = 'S'
                        WHERE c.relnamespace = 'public'::regnamespace
                          AND has_table_privilege('beauty_app', c.oid, 'INSERT')
                          AND CASE WHEN s.relkind = 'S' THEN NOT has_sequence_privilege('beauty_app', s.oid, 'USAGE') ELSE false END
                        ORDER BY 1""")) {
                    while (rows.next()) {
                        denied.add(rows.getString(1));
                    }
                }
                assertThat(denied).isEmpty();

                statement.execute("SET ROLE beauty_app");
                try (var rows = statement.executeQuery("SELECT nextval('appointment_event_id_seq')")) {
                    assertThat(rows.next()).isTrue();
                }
            }
        }
    }
}
