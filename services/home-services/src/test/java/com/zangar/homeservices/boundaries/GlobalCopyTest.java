package com.zangar.homeservices.boundaries;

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
import org.testcontainers.postgresql.PostgreSQLContainer;

/** Stage 5: every platform-bound table of the real schema is copied to another server and reconciles. */
class GlobalCopyTest {
    private static DriverManagerDataSource source(PostgreSQLContainer container) {
        return new DriverManagerDataSource(container.getJdbcUrl(), container.getUsername(), container.getPassword());
    }

    @Test
    void copiesTheRealSchemaIntoPlatformAndReconciles() {
        try (PostgreSQLContainer home = new PostgreSQLContainer("postgres:17");
             PostgreSQLContainer platform = new PostgreSQLContainer("postgres:17")) {
            home.start();
            platform.start();
            var homeDb = source(home);
            var platformDb = source(platform);
            Flyway.configure().dataSource(homeDb).locations("classpath:db/migration")
                    .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
            new MigrationOrchestrator(Map.of())
                    .migrate(List.of(MigrationTarget.platform("platform_db", "platform_db", platformDb)));
            seed(new JdbcTemplate(homeDb));

            List<String> tables = GlobalTables.of("home", true);
            var copy = new GlobalCopy(homeDb, platformDb, "home");
            var checks = copy.copy(tables);

            assertThat(checks).extracting(TableCheck::table).containsExactlyElementsOf(tables);
            assertThat(checks).allMatch(TableCheck::matches);
            assertThat(checks).filteredOn(c -> c.sourceRows() > 0).extracting(TableCheck::table).contains("city",
                    "vertical", "platform_maintenance", "user_profile", "user_address", "user_avatar",
                    "notification_device", "notification_preference", "mkt_consent", "account_deletion_request");
            assertThat(copy.verify(tables)).isEqualTo(checks);
        }
    }

    private static void seed(JdbcTemplate sql) {
        sql.update("INSERT INTO user_profile (subject, display_name, city) SELECT 'u-1', 'Test', min(slug) FROM city");
        sql.update("INSERT INTO user_address (id, owner_subject, street, latitude, longitude) "
                + "VALUES (gen_random_uuid(), 'u-1', 'Street 1', 43.238949, 76.889709)");
        sql.update("INSERT INTO user_avatar (id, subject, content_type, size_bytes, storage_key) "
                + "VALUES (gen_random_uuid(), 'u-1', 'image/png', 10, 'k-1')");
        sql.update("INSERT INTO notification_device (id, subject, app, installation_id, token, locale) "
                + "VALUES (gen_random_uuid(), 'u-1', 'client', gen_random_uuid(), repeat('t', 40), 'kk')");
        sql.update("INSERT INTO notification_preference (subject, app) VALUES ('u-1', 'client')");
        sql.update("INSERT INTO mkt_consent (subject, channel, granted) VALUES ('u-1', 'push', true)");
        sql.update("INSERT INTO account_deletion_request (subject, status, requested_at, scheduled_for) "
                + "VALUES ('u-1', 'pending', now(), now() + interval '30 days')");
    }
}
