package com.zangar.dbrouting.migration;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationInfo;
import org.flywaydb.core.api.output.ValidateResult;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Flyway over many databases. Each database keeps its own history per location set. All targets pass
 * preflight before anything is applied; the first failure stops the run. Forward-only: an applied target is
 * not rolled back.
 */
public final class MigrationOrchestrator {
    private static final long LOCK_KEY = 0x5A52_4D49_4752L;
    private static final String PLATFORM_HISTORY = "flyway_history_platform";
    private static final String SHARED_HISTORY = "flyway_history_shared";

    private final String platformLocation;
    private final String sharedLocation;
    private final Map<String, String> domainLocations;

    private record Part(String historyTable, String location) { }

    public MigrationOrchestrator(Map<String, String> domainLocations) {
        this("classpath:zangar-routing/db/migration/platform",
                "classpath:zangar-routing/db/migration/shared-infrastructure", domainLocations);
    }

    public MigrationOrchestrator(String platformLocation, String sharedLocation,
                                 Map<String, String> domainLocations) {
        this.platformLocation = platformLocation;
        this.sharedLocation = sharedLocation;
        this.domainLocations = Map.copyOf(domainLocations);
    }

    /** Checks ownership and validates applied checksums; lists pending migrations. Changes nothing. */
    public List<TargetReport> dryRun(List<MigrationTarget> targets) {
        Map<String, String> owners = new HashMap<>();
        List<TargetReport> reports = new ArrayList<>();
        for (MigrationTarget target : targets) {
            String owner = String.valueOf(target.domain());
            String previous = owners.putIfAbsent(target.database(), owner);
            reports.add(previous != null && !previous.equals(owner)
                    ? failed(target, "database is declared for both " + previous + " and " + owner)
                    : preflight(target));
        }
        return reports;
    }

    public List<TargetReport> migrate(List<MigrationTarget> targets) {
        List<TargetReport> preflight = dryRun(targets);
        if (preflight.stream().anyMatch(r -> r.status() == TargetReport.Status.FAILED)) {
            return preflight.stream().map(r -> r.status() == TargetReport.Status.FAILED ? r
                    : new TargetReport(r.target(), TargetReport.Status.SKIPPED, r.migrations(), null)).toList();
        }
        List<TargetReport> reports = new ArrayList<>();
        boolean stopped = false;
        for (int i = 0; i < targets.size(); i++) {
            TargetReport report = stopped ? new TargetReport(targets.get(i).name(), TargetReport.Status.SKIPPED,
                    preflight.get(i).migrations(), null) : apply(targets.get(i));
            stopped |= report.status() == TargetReport.Status.FAILED;
            reports.add(report);
        }
        return reports;
    }

    private List<Part> parts(MigrationTarget target) {
        if (target.domain() == null) {
            return List.of(new Part(PLATFORM_HISTORY, platformLocation));
        }
        String location = domainLocations.get(target.domain());
        if (location == null) {
            throw new IllegalStateException("no migration location for domain " + target.domain());
        }
        return List.of(new Part(SHARED_HISTORY, sharedLocation),
                new Part("flyway_history_" + target.domain(), location));
    }

    private static Flyway flyway(MigrationTarget target, Part part) {
        return Flyway.configure().dataSource(target.dataSource()).locations(part.location())
                .table(part.historyTable()).baselineOnMigrate(true).baselineVersion("0")
                .failOnMissingLocations(true).ignoreMigrationPatterns("*:pending").load();
    }

    private TargetReport preflight(MigrationTarget target) {
        try (Connection connection = target.dataSource().getConnection()) {
            requireOwnership(connection, target);
            List<String> pending = new ArrayList<>();
            for (Part part : parts(target)) {
                Flyway flyway = flyway(target, part);
                ValidateResult validation = flyway.validateWithResult();
                if (!validation.validationSuccessful) {
                    return failed(target, part.historyTable() + ": " + validation.getAllErrorMessages());
                }
                for (MigrationInfo info : flyway.info().pending()) {
                    pending.add(describe(part, info));
                }
            }
            return new TargetReport(target.name(), TargetReport.Status.PENDING, pending, null);
        } catch (SQLException | RuntimeException e) {
            return failed(target, e.getMessage());
        }
    }

    private TargetReport apply(MigrationTarget target) {
        List<String> applied = new ArrayList<>();
        // The session lock covers all history tables of this database for the whole run.
        try (Connection lock = target.dataSource().getConnection()) {
            if (!single(lock, "SELECT pg_try_advisory_lock(" + LOCK_KEY + ")").equals("t")) {
                return failed(target, "another migration run holds the lock");
            }
            try {
                requireOwnership(lock, target);
                for (Part part : parts(target)) {
                    Flyway flyway = flyway(target, part);
                    List<String> pending = new ArrayList<>();
                    for (MigrationInfo info : flyway.info().pending()) {
                        pending.add(describe(part, info));
                    }
                    try {
                        flyway.migrate();
                    } catch (RuntimeException e) {
                        addCommitted(applied, flyway, part, pending, e);
                        throw e;
                    }
                    applied.addAll(pending);
                    if (SHARED_HISTORY.equals(part.historyTable())) {
                        new JdbcTemplate(target.dataSource()).update("INSERT INTO zr_database_identity "
                                + "(domain_code) VALUES (?) ON CONFLICT DO NOTHING", target.domain());
                        requireOwnership(lock, target);
                    }
                }
                return new TargetReport(target.name(), TargetReport.Status.APPLIED, applied, null);
            } finally {
                single(lock, "SELECT pg_advisory_unlock(" + LOCK_KEY + ")");
            }
        } catch (SQLException | RuntimeException e) {
            return new TargetReport(target.name(), TargetReport.Status.FAILED, applied, e.getMessage());
        }
    }

    /** A failed run may still have committed earlier migrations; the history says which. */
    private static void addCommitted(List<String> applied, Flyway flyway, Part part, List<String> pending,
                                     RuntimeException failure) {
        try {
            for (MigrationInfo info : flyway.info().applied()) {
                if (!info.getState().isFailed() && pending.contains(describe(part, info))) {
                    applied.add(describe(part, info));
                }
            }
        } catch (RuntimeException secondary) {
            failure.addSuppressed(secondary);
        }
    }

    private static void requireOwnership(Connection connection, MigrationTarget target) throws SQLException {
        boolean identity = exists(connection, "zr_database_identity");
        if (target.domain() == null) {
            if (identity || exists(connection, SHARED_HISTORY)) {
                throw new IllegalStateException("this database is a domain shard, not the platform database");
            }
            return;
        }
        if (exists(connection, PLATFORM_HISTORY)) {
            throw new IllegalStateException("this database is the platform database, not a domain shard");
        }
        if (identity) {
            String owner = single(connection, "SELECT coalesce(max(domain_code), '') FROM zr_database_identity");
            if (!owner.isEmpty() && !owner.equals(target.domain())) {
                throw new IllegalStateException("database belongs to domain " + owner + ", not " + target.domain());
            }
        }
    }

    private static boolean exists(Connection connection, String table) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement("SELECT to_regclass(?) IS NOT NULL")) {
            statement.setString(1, table);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() && rows.getBoolean(1);
            }
        }
    }

    private static String single(Connection connection, String sql) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql);
             ResultSet rows = statement.executeQuery()) {
            rows.next();
            return rows.getString(1);
        }
    }

    private static String describe(Part part, MigrationInfo info) {
        return part.historyTable() + ":" + info.getVersion() + " " + info.getDescription();
    }

    private static TargetReport failed(MigrationTarget target, String error) {
        return new TargetReport(target.name(), TargetReport.Status.FAILED, List.of(), error);
    }
}
