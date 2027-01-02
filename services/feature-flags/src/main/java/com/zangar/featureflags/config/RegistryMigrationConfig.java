package com.zangar.featureflags.config;

import com.zangar.dbrouting.migration.MigrationOrchestrator;
import com.zangar.dbrouting.migration.MigrationTarget;
import com.zangar.dbrouting.migration.TargetReport;
import java.util.List;
import java.util.Map;
import org.springframework.boot.flyway.autoconfigure.FlywayMigrationStrategy;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * One migration job for both parts of platform_db: the flag tables (this service's history), then the shard registry
 * with the history table the routing library's orchestrator uses. Runs only where Flyway is enabled, never at runtime.
 */
@Configuration
public class RegistryMigrationConfig {
    @Bean
    FlywayMigrationStrategy platformDatabaseMigration() {
        return flyway -> {
            flyway.migrate();
            var dataSource = flyway.getConfiguration().getDataSource();
            TargetReport report = new MigrationOrchestrator(Map.of())
                    .migrate(List.of(MigrationTarget.platform("platform_db", "platform_db", dataSource))).getFirst();
            if (report.status() != TargetReport.Status.APPLIED) {
                throw new IllegalStateException("registry migration failed: " + report.error());
            }
        };
    }
}
