package com.zangar.dbrouting.globalcopy;

import java.util.ArrayList;
import java.util.List;
import java.util.function.UnaryOperator;
import javax.sql.DataSource;
import org.springframework.jdbc.datasource.DriverManagerDataSource;

/**
 * Operator entry point of the platform copy. Nothing runs it automatically. Credentials come from the environment and
 * are not printed; the output holds table names, counts and checksums only.
 */
public final class GlobalCopyCli {
    private static final String USAGE = "usage: copy|verify <home|beauty> [--include-personal] | discard <home|beauty>";

    private final UnaryOperator<String> environment;

    public GlobalCopyCli(UnaryOperator<String> environment) {
        this.environment = environment;
    }

    public record Outcome(boolean matches, List<String> lines) { }

    public static void main(String[] args) {
        Outcome outcome = new GlobalCopyCli(System::getenv).run(List.of(args));
        outcome.lines().forEach(System.out::println);
        if (!outcome.matches()) {
            System.exit(1);
        }
    }

    public Outcome run(List<String> args) {
        boolean personal = args.size() == 3 && args.get(2).equals("--include-personal");
        if (args.size() != 2 && !personal || !List.of("copy", "verify", "discard").contains(args.get(0))
                || personal && args.get(0).equals("discard")) {
            throw new IllegalArgumentException(USAGE);
        }
        String domain = args.get(1);
        GlobalCopy copy = new GlobalCopy(dataSource("SOURCE_DB"), dataSource("PLATFORM_DB"), domain);
        if (args.get(0).equals("discard")) {
            return new Outcome(true, List.of("removed " + copy.discard() + " copy rows of " + domain));
        }
        List<String> tables = GlobalTables.of(domain, personal);
        List<TableCheck> checks = args.get(0).equals("copy") ? copy.copy(tables) : copy.verify(tables);
        boolean matches = checks.stream().allMatch(TableCheck::matches);
        List<String> lines = new ArrayList<>(checks.stream().map(TableCheck::toString).toList());
        lines.add((matches ? "RECONCILED " : "NOT RECONCILED ") + checks.size() + " tables of " + domain);
        return new Outcome(matches, lines);
    }

    private DataSource dataSource(String prefix) {
        return new DriverManagerDataSource(require(prefix + "_URL"), require(prefix + "_USER"),
                require(prefix + "_PASSWORD"));
    }

    private String require(String name) {
        String value = environment.apply(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("environment variable is not set: " + name);
        }
        return value;
    }
}
