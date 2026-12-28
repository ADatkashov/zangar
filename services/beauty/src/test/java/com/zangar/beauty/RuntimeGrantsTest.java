package com.zangar.beauty;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.DriverManager;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.PostgreSQLContainer;

/** The shipped grant script satisfies the shipped privilege check after all migrations. */
class RuntimeGrantsTest {
    private static String script(String name) throws Exception {
        return Files.readString(Path.of("src/main/resources/ops/" + name))
                .replace(":'runtime_role'", "'beauty_app'")
                .replace(":runtime_role", "beauty_app")
                .replace("\\gset", ";");
    }

    @Test
    void grantsPassTheCheck() throws Exception {
        try (var postgres = new PostgreSQLContainer<>("postgres:16")) {
            postgres.start();
            Flyway.configure().dataSource(postgres.getJdbcUrl(), postgres.getUsername(), postgres.getPassword()).load().migrate();
            try (var connection = DriverManager.getConnection(postgres.getJdbcUrl(), postgres.getUsername(), postgres.getPassword());
                 var statement = connection.createStatement()) {
                statement.execute("CREATE ROLE beauty_app LOGIN NOINHERIT PASSWORD 'app'");
                statement.execute("REVOKE ALL ON DATABASE " + postgres.getDatabaseName() + " FROM PUBLIC");
                statement.execute("GRANT CONNECT ON DATABASE " + postgres.getDatabaseName() + " TO beauty_app");
                statement.execute("REVOKE ALL ON SCHEMA public FROM PUBLIC");
                statement.execute(script("runtime-grants.sql"));
                statement.execute(script("check-runtime-grants.sql"));
            }
        }
    }
}
