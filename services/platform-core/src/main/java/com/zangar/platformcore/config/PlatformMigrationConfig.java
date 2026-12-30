package com.zangar.platformcore.config;

import javax.sql.DataSource;
import org.flywaydb.core.Flyway;
import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * One migration job for the {@code core} schema of platform_db: the channel tables of platform/global-data with their
 * own history, then this service's tables. The {@code public} schema belongs to feature-flags and is never touched.
 * Runs only where Flyway is enabled, never at runtime.
 */
@Configuration
public class PlatformMigrationConfig {
    public static final String SCHEMA = "core";

    @Bean
    FlywayMigrationStrategy coreSchemaMigration() {
        return flyway -> migrate(flyway.getConfiguration().getDataSource());
    }

    public static void migrate(DataSource dataSource) {
        history(dataSource, "flyway_history_global", "classpath:zangar-global/db/migration/platform-core");
        history(dataSource, "flyway_schema_history", "classpath:db/migration");
    }

    private static void history(DataSource dataSource, String table, String location) {
        Flyway.configure().dataSource(dataSource).defaultSchema(SCHEMA).schemas(SCHEMA).table(table)
                // The schema is shared by the two histories, so it is not empty for the second one.
                .baselineOnMigrate(true).baselineVersion("0").locations(location).load().migrate();
    }
}
