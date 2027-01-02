package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.dbrouting.globalcopy.GlobalCopy;
import com.zangar.dbrouting.globalcopy.GlobalTables;
import com.zangar.dbrouting.globalcopy.TableCheck;
import com.zangar.dbrouting.migration.MigrationOrchestrator;
import com.zangar.dbrouting.migration.MigrationTarget;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.testcontainers.containers.PostgreSQLContainer;

/** Stage 5: Beauty's platform-bound tables are copied to another server and reconcile. */
class GlobalCopyTest {
    private static DriverManagerDataSource source(PostgreSQLContainer<?> container) {
        return new DriverManagerDataSource(container.getJdbcUrl(), container.getUsername(), container.getPassword());
    }

    @Test
    void copiesTheRealSchemaIntoPlatformAndReconciles() {
        try (var beauty = new PostgreSQLContainer<>("postgres:17");
             var platform = new PostgreSQLContainer<>("postgres:17")) {
            beauty.start();
            platform.start();
            var beautyDb = source(beauty);
            var platformDb = source(platform);
            Flyway.configure().dataSource(beautyDb).locations("classpath:db/migration").load().migrate();
            new MigrationOrchestrator(Map.of())
                    .migrate(List.of(MigrationTarget.platform("platform_db", "platform_db", platformDb)));
            var sql = new JdbcTemplate(beautyDb);
            sql.update("INSERT INTO control_operator (subject, display_name, role, invited_by) "
                    + "VALUES ('op-1', 'Test', 'super_admin', 'test')");
            sql.update("INSERT INTO notification_device (id, subject, app, installation_id, token, locale) "
                    + "VALUES (gen_random_uuid(), 'u-1', 'client', gen_random_uuid(), repeat('t', 40), 'ru')");
            sql.update("INSERT INTO notification_preference (subject, app) VALUES ('u-1', 'client')");

            List<String> tables = GlobalTables.of("beauty", true);
            var checks = new GlobalCopy(beautyDb, platformDb, "beauty").copy(tables);

            assertThat(checks).allMatch(TableCheck::matches).extracting(TableCheck::sourceRows)
                    .containsExactly(1, 1, 1);
        }
    }
}
