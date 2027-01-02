package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.registry.CityIds;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.function.UnaryOperator;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

/**
 * Operator entry point of a city move (docs/database/CITY_MOVE_RUNBOOK.md). It takes names and ids only, never SQL.
 * Credentials come from the environment and are not printed.
 */
public final class CityMoveCli {
    private static final String USAGE = "usage: plan|migrate|refresh <home|beauty> <city-slug> <logical-shard-code>"
            + " | resume|rollback|reverse <home|beauty> <migration-id>";

    private final UnaryOperator<String> environment;
    private final DataSource platform;
    private final ShardConnector shards;

    public CityMoveCli(UnaryOperator<String> environment) {
        this.environment = environment;
        this.platform = dataSource(require("PLATFORM_DB_URL"), "PLATFORM_DB_USER", "PLATFORM_DB_PASSWORD");
        this.shards = shard -> {
            String prefix = "SHARD_" + shard.code().toUpperCase(Locale.ROOT).replace('-', '_') + "_ADMIN_";
            return dataSource(shard.jdbcUrl(), prefix + "USER", prefix + "PASSWORD");
        };
    }

    public static void main(String[] args) {
        System.out.println(new CityMoveCli(System::getenv).run(List.of(args)));
    }

    public String run(List<String> args) {
        if (args.size() < 3 || args.size() > 4 || !List.of("home", "beauty").contains(args.get(1))) {
            throw new IllegalArgumentException(USAGE);
        }
        String command = args.get(0);
        String domain = args.get(1);
        CityMigrator migrator = new CityMigrator(platform, shards);
        if (args.size() == 3) {
            UUID id = UUID.fromString(args.get(2));
            return switch (command) {
                case "resume" -> describe(migrator.resume(id, planOf(domain, id)));
                case "reverse" -> describe(migrator.reverse(id, planOf(domain, id)));
                case "rollback" -> {
                    migrator.rollback(id);
                    yield "rolled back " + id;
                }
                default -> throw new IllegalArgumentException(USAGE);
            };
        }
        if (!List.of("plan", "migrate", "refresh").contains(command)) {
            throw new IllegalArgumentException(USAGE);
        }
        UUID city = CityIds.of(args.get(2));
        UUID target = new JdbcTemplate(platform).queryForList("SELECT id FROM logical_shard WHERE domain_code = ? "
                + "AND code = ?", UUID.class, domain, args.get(3)).stream().findFirst()
                .orElseThrow(() -> new RoutingException("no logical shard " + args.get(3)));
        TablePlan plan = TablePlan.load(sourceOf(domain, city), domain);
        // refresh: the target still holds the stale copy of an earlier move and may be overwritten.
        return describe(migrator.migrate(new CityMigrator.Request(plan, city, target, "plan".equals(command),
                "refresh".equals(command))));
    }

    private TablePlan planOf(String domain, UUID migrationId) {
        UUID city = new JdbcTemplate(platform).queryForObject("SELECT city_id FROM shard_migration WHERE id = ?",
                UUID.class, migrationId);
        return TablePlan.load(sourceOf(domain, city), domain);
    }

    /** The catalog of the shard that currently owns the city. */
    private DataSource sourceOf(String domain, UUID city) {
        var row = new JdbcTemplate(platform).queryForMap("SELECT p.code, p.jdbc_url FROM domain_city_route r "
                + "JOIN logical_shard l ON l.id = r.logical_shard_id JOIN physical_shard p "
                + "ON p.id = l.physical_shard_id WHERE r.domain_code = ? AND r.city_id = ?", domain, city);
        String prefix = "SHARD_" + row.get("code").toString().toUpperCase(Locale.ROOT).replace('-', '_') + "_ADMIN_";
        return dataSource(row.get("jdbc_url").toString(), prefix + "USER", prefix + "PASSWORD");
    }

    private static String describe(CityMigrator.Result result) {
        return "migration " + result.migrationId() + " reached " + result.reached() + ", route version "
                + result.routingVersion() + (result.rows().isEmpty() ? "" : ", rows " + result.rows());
    }

    private DataSource dataSource(String url, String userVariable, String passwordVariable) {
        return new DriverManagerDataSource(url, require(userVariable), require(passwordVariable));
    }

    private String require(String name) {
        String value = environment.apply(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("environment variable is not set: " + name);
        }
        return value;
    }
}
