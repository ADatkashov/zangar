package com.zangar.dbrouting.domain;

import javax.sql.DataSource;
import org.flywaydb.core.Flyway;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Makes an existing domain database a shard: fence and event tables in their own Flyway history, plus the domain
 * identity. Run by the migration owner after the domain's migrations; safe to repeat.
 */
public final class ShardInfrastructure {
    private ShardInfrastructure() { }

    public static void install(DataSource owner, String domain) {
        Flyway.configure().dataSource(owner)
                .locations("classpath:zangar-routing/db/migration/shared-infrastructure")
                .table("flyway_history_shared").baselineOnMigrate(true).baselineVersion("0")
                .failOnMissingLocations(true).load().migrate();
        JdbcTemplate jdbc = new JdbcTemplate(owner);
        jdbc.update("INSERT INTO zr_database_identity (domain_code) VALUES (?) ON CONFLICT DO NOTHING", domain);
        // The runtime role proves it reached its own domain's database; the value is not sensitive.
        jdbc.execute("GRANT SELECT ON zr_database_identity TO PUBLIC");
        String current = jdbc.queryForObject("SELECT domain_code FROM zr_database_identity", String.class);
        if (!domain.equals(current)) {
            throw new IllegalStateException("database belongs to domain " + current + ", not " + domain);
        }
    }
}
