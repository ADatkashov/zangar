package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.admin.ShardFence;
import com.zangar.dbrouting.registry.JdbcRegistrySource;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.ShardState;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Moves one city of one domain between two shards. Writes to the city are rejected from the fence until the
 * switch (this is not zero downtime). Source rows are never deleted. Every step is journalled in
 * {@code shard_migration}; a failure before the switch rolls the route back to the source, a dead orchestrator is
 * continued with {@link #resume}, and a switched move is undone with {@link #reverse}.
 */
public final class CityMigrator {
    public enum Step { PREFLIGHT, INITIAL_COPY, FENCED, FINAL_SYNC, VERIFIED, SWITCHED, ROLLED_BACK }

    public record Request(TablePlan plan, UUID cityId, UUID targetLogicalShardId, boolean dryRun,
                          boolean replaceTargetRows) { }

    public record Result(UUID migrationId, Step reached, Map<String, Long> rows, long routingVersion) { }

    private static final Logger LOG = LoggerFactory.getLogger(CityMigrator.class);

    private final DataSource platform;
    private final ShardConnector shards;
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;
    private final Consumer<Step> listener;

    private record Move(UUID id, String domain, UUID city, UUID sourceLogical, UUID targetLogical,
                        DataSource source, DataSource target) { }

    private record Journal(String domain, UUID city, UUID sourceLogical, UUID targetLogical, String status) { }

    private record Slots(int source, int target) { }

    public CityMigrator(DataSource platform, ShardConnector shards) {
        this(platform, shards, step -> { });
    }

    /** The listener runs synchronously after each step (progress reporting, fault injection). */
    public CityMigrator(DataSource platform, ShardConnector shards, Consumer<Step> listener) {
        this.platform = platform;
        this.shards = shards;
        this.jdbc = new JdbcTemplate(platform);
        this.transaction = new TransactionTemplate(new DataSourceTransactionManager(platform));
        this.listener = listener;
    }

    public Result migrate(Request request) {
        String domain = request.plan().domain();
        Move move = plan(request);
        CityDataSync sync = sync(move, request.plan());
        Map<String, Long> rows = preflight(sync, move, request.replaceTargetRows());
        requireMovable(sync, move);
        if (request.dryRun()) {
            journalStart(move, "DRY_RUN");
            event(move.id(), Step.PREFLIGHT, "dry run, rows to move: " + rows + unassigned(sync));
            return new Result(move.id(), Step.PREFLIGHT, rows, version(domain, request.cityId()));
        }
        try (var lock = CityMoveLock.acquire(platform, domain, move.city())) {
            // Preflight ran unlocked: claim the city only if it still lives on the source.
            transaction.executeWithoutResult(tx -> {
                requireActiveOnSource(move, lockRoute(domain, move.city()));
                journalStart(move, "COPYING");
            });
            return run(move, request.plan(), sync, "COPYING", rows);
        }
    }

    /**
     * Continues a migration whose orchestrator died, from the last journalled state. Every step repeats safely. One
     * that had already failed is rolled back instead; one that had switched is reported as done.
     */
    public Result resume(UUID migrationId, TablePlan plan) {
        Journal journal = journal(migrationId);
        if (!plan.domain().equals(journal.domain())) {
            throw new RoutingException("migration " + migrationId + " belongs to domain " + journal.domain());
        }
        try (var lock = CityMoveLock.acquire(platform, journal.domain(), journal.city())) {
            String status = journal(migrationId).status();
            if ("SWITCHED".equals(status)) {
                return new Result(migrationId, Step.SWITCHED, Map.of(), version(journal.domain(), journal.city()));
            }
            if ("FAILED".equals(status)) {
                rollback(migrationId);
                return new Result(migrationId, Step.ROLLED_BACK, Map.of(), version(journal.domain(), journal.city()));
            }
            if (!List.of("COPYING", "FENCED", "VERIFIED").contains(status)) {
                throw new RoutingException("migration " + migrationId + " cannot be resumed from " + status);
            }
            Move move = new Move(migrationId, journal.domain(), journal.city(), journal.sourceLogical(),
                    journal.targetLogical(), shards.connect(shardOf(journal.sourceLogical())),
                    shards.connect(shardOf(journal.targetLogical())));
            event(migrationId, Step.PREFLIGHT, "resumed from " + status);
            return run(move, plan, sync(move, plan), status, Map.of());
        }
    }

    /**
     * Undoes a switched migration by moving the city back, including everything written since the switch. The rows
     * kept on the old shard are brought up to date: those deleted since are deleted there too.
     */
    public Result reverse(UUID migrationId, TablePlan plan) {
        Journal journal = journal(migrationId);
        if (!"SWITCHED".equals(journal.status())) {
            throw new RoutingException("only a switched migration can be reversed, not " + journal.status());
        }
        UUID latest = jdbc.queryForObject("SELECT id FROM shard_migration WHERE domain_code = ? AND city_id = ? "
                + "AND status = 'SWITCHED' ORDER BY finished_at DESC LIMIT 1", UUID.class, journal.domain(),
                journal.city());
        if (!migrationId.equals(latest)) {
            throw new RoutingException("the city moved again after migration " + migrationId);
        }
        return migrate(new Request(plan, journal.city(), journal.sourceLogical(), false, true));
    }

    private Result run(Move move, TablePlan plan, CityDataSync sync, String from, Map<String, Long> rows) {
        try {
            String status = from;
            ShardFence.hideUnservedRows(move.source());
            ShardFence.hideUnservedRows(move.target());
            if ("COPYING".equals(status)) {
                initialCopy(move, sync, rows);
                status = "FENCED";
            }
            if ("FENCED".equals(status)) {
                finalSync(move, plan, sync);
            }
            // Also on resume: a source that is fenced or already given away is frozen, so this still has to hold.
            var expected = sync.fingerprints(move.source());
            var actual = sync.fingerprints(move.target());
            if (!expected.equals(actual)) {
                throw new RoutingException("verification failed: source " + expected + " target " + actual);
            }
            if (!"VERIFIED".equals(status)) {
                if (jdbc.update("UPDATE shard_migration SET status = 'VERIFIED' WHERE id = ? AND status = 'FENCED'",
                        move.id()) != 1) {
                    throw new RoutingException("the migration was rolled back during verification");
                }
                done(move, Step.VERIFIED, "row counts and checksums match: " + actual);
            }
            long version = switchRoute(move);
            event(move.id(), Step.SWITCHED, "route switched at v" + version);
            listener.accept(Step.SWITCHED);
            return new Result(move.id(), Step.SWITCHED, rows, version);
        } catch (SQLException | RuntimeException failure) {
            // Database messages can quote row values; only their codes are kept and passed on.
            String reason = Failures.describe(failure);
            fail(move, reason);
            throw new RoutingException("city migration " + move.id() + " failed: " + reason, failure);
        }
    }

    private void initialCopy(Move move, CityDataSync sync, Map<String, Long> rows) throws SQLException {
        event(move.id(), Step.PREFLIGHT, "rows to move: " + rows);
        listener.accept(Step.PREFLIGHT);
        Slots slots = slots(move);
        if (slots.target() != 0) {
            // Cities served elsewhere must not become writable on this shard through copied or later rows.
            jdbc.queryForList("SELECT r.city_id FROM domain_city_route r JOIN logical_shard l "
                    + "ON l.id = r.logical_shard_id WHERE r.domain_code = ? AND l.physical_shard_id <> ?",
                    UUID.class, move.domain(), shardOf(move.targetLogical()).id())
                    .forEach(city -> ShardFence.disown(move.target(), move.domain(), city));
        }
        openImport(move);
        sync.sync(move.id(), slots.source() == 0);
        done(move, Step.INITIAL_COPY, "initial copy complete");

        fenceSource(move);
        done(move, Step.FENCED, "source fenced, route MIGRATING");
    }

    private void finalSync(Move move, TablePlan plan, CityDataSync sync) throws SQLException {
        Slots slots = slots(move);
        openImport(move);
        sync.sync(move.id(), slots.source() == 0);
        ShardSequences.align(move.source(), slots.source(), move.target(), slots.target(), plan);
        done(move, Step.FINAL_SYNC, "final sync complete, sequences aligned");
    }

    private void openImport(Move move) {
        ShardFence.set(move.target(), move.domain(), move.city(), version(move.domain(), move.city()),
                ShardFence.State.IMPORTING, move.id());
    }

    private CityDataSync sync(Move move, TablePlan plan) {
        return new CityDataSync(move.source(), move.target(), plan, move.city());
    }

    /** Assigns each shard its sequence slot once; the source of a domain's first move gets slot 0. */
    /** Early answer for the domain's own rules, so that a dry run reports them; the copy asks again. */
    private void requireMovable(CityDataSync sync, Move move) {
        Integer slot = jdbc.queryForObject("SELECT sequence_slot FROM physical_shard WHERE id = ?", Integer.class,
                shardOf(move.sourceLogical()).id());
        if (slot == null || slot == 0) {
            try {
                sync.requireMovable();
            } catch (SQLException e) {
                throw new RoutingException("cannot check whether the city may move: " + Failures.describe(e), e);
            }
        }
    }

    private Slots slots(Move move) {
        UUID source = shardOf(move.sourceLogical()).id();
        UUID target = shardOf(move.targetLogical()).id();
        return transaction.execute(tx -> {
            jdbc.queryForList("SELECT id FROM physical_shard WHERE domain_code = ? ORDER BY id FOR NO KEY UPDATE",
                    move.domain());
            return new Slots(slot(move.domain(), source), slot(move.domain(), target));
        });
    }

    private int slot(String domain, UUID physical) {
        Integer known = jdbc.queryForObject("SELECT sequence_slot FROM physical_shard WHERE id = ?", Integer.class,
                physical);
        if (known != null) {
            return known;
        }
        return jdbc.queryForObject("UPDATE physical_shard SET sequence_slot = (SELECT coalesce(max(sequence_slot) + 1, 0)"
                + " FROM physical_shard WHERE domain_code = ?) WHERE id = ? RETURNING sequence_slot", Integer.class,
                domain, physical);
    }

    private Journal journal(UUID migrationId) {
        var row = jdbc.queryForMap("SELECT * FROM shard_migration WHERE id = ?", migrationId);
        return new Journal((String) row.get("domain_code"), (UUID) row.get("city_id"),
                (UUID) row.get("source_logical_id"), (UUID) row.get("target_logical_id"), (String) row.get("status"));
    }

    private static String unassigned(CityDataSync sync) {
        try {
            var rows = sync.rowsWithoutCity();
            return rows.isEmpty() ? "" : "; rows with no city stay behind: " + rows;
        } catch (SQLException e) {
            throw new RoutingException("preflight failed: " + e.getMessage(), e);
        }
    }

    /** Also finishes a migration whose orchestrator died. Refused once the route has been switched. */
    public void rollback(UUID migrationId) {
        var row = jdbc.queryForMap("SELECT * FROM shard_migration WHERE id = ?", migrationId);
        if (List.of("SWITCHED", "DRY_RUN", "ROLLED_BACK").contains((String) row.get("status"))) {
            throw new RoutingException("migration " + migrationId + " cannot be rolled back from "
                    + row.get("status") + "; after a switch, reverse() it instead");
        }
        String domain = (String) row.get("domain_code");
        UUID city = (UUID) row.get("city_id");
        UUID sourceLogical = (UUID) row.get("source_logical_id");
        UUID targetLogical = (UUID) row.get("target_logical_id");
        DataSource source = shards.connect(shardOf(sourceLogical));
        DataSource target = shards.connect(shardOf(targetLogical));
        transaction.executeWithoutResult(tx -> {
            var route = lockRoute(domain, city);
            if (!sourceLogical.equals(route.get("logical_shard_id"))) {
                throw new RoutingException("the route no longer points at the migration source");
            }
            long current = ((Number) route.get("routing_version")).longValue();
            // Always a new version: a fence may already carry current + 1 if the orchestrator died mid-step.
            long next = current + 1;
            ShardFence.abandon(target, domain, city, next);
            ShardFence.set(source, domain, city, next,
                    shardOf(sourceLogical).state().writable() ? ShardFence.State.OPEN : ShardFence.State.FENCED, null);
            jdbc.update("UPDATE domain_city_route SET state = 'ACTIVE' WHERE domain_code = ? AND city_id = ?",
                    domain, city);
            jdbc.update("UPDATE shard_migration SET status = 'ROLLED_BACK', finished_at = current_timestamp "
                    + "WHERE id = ?", migrationId);
            event(migrationId, Step.ROLLED_BACK, "route stays on the source at v" + next);
        });
    }

    private Move plan(Request request) {
        String domain = request.plan().domain();
        var route = jdbc.queryForList("SELECT logical_shard_id, state FROM domain_city_route "
                + "WHERE domain_code = ? AND city_id = ?", domain, request.cityId());
        if (route.isEmpty()) {
            throw new RoutingException.Unroutable("no route for domain=" + domain + " city=" + request.cityId());
        }
        if (!"ACTIVE".equals(route.getFirst().get("state"))) {
            throw new RoutingException("only an ACTIVE route can be migrated, not " + route.getFirst().get("state"));
        }
        UUID sourceLogical = (UUID) route.getFirst().get("logical_shard_id");
        RegistrySnapshot.PhysicalShard source = shardOf(sourceLogical);
        RegistrySnapshot.PhysicalShard target = shardOf(request.targetLogicalShardId());
        if (!target.domain().equals(domain)) {
            throw new RoutingException("target shard belongs to domain " + target.domain());
        }
        if (source.id().equals(target.id())) {
            throw new RoutingException("source and target are the same physical shard");
        }
        if (target.state() != ShardState.ACTIVE) {
            throw new RoutingException("target shard is " + target.state());
        }
        return new Move(UUID.randomUUID(), domain, request.cityId(), sourceLogical, request.targetLogicalShardId(),
                shards.connect(source), shards.connect(target));
    }

    private Map<String, Long> preflight(CityDataSync sync, Move move, boolean replaceTargetRows) {
        try {
            List<String> problems = sync.schemaProblems();
            sync.requireImportRights();
            if (!problems.isEmpty()) {
                throw new RoutingException("preflight failed: " + String.join("; ", problems));
            }
            var existing = sync.fingerprints(move.target());
            if (!replaceTargetRows && existing.values().stream().anyMatch(f -> f.rows() > 0)) {
                throw new RoutingException("preflight failed: the target already has rows of this city "
                        + "(set replaceTargetRows to overwrite that stale copy)");
            }
            Map<String, Long> rows = new java.util.LinkedHashMap<>();
            sync.fingerprints(move.source()).forEach((table, print) -> rows.put(table, print.rows()));
            return rows;
        } catch (SQLException e) {
            throw new RoutingException("preflight failed: " + e.getMessage(), e);
        }
    }

    private void fenceSource(Move move) {
        transaction.executeWithoutResult(tx -> {
            var route = lockRoute(move.domain(), move.city());
            requireStatus(move, "COPYING");
            requireActiveOnSource(move, route);
            long next = ((Number) route.get("routing_version")).longValue() + 1;
            // Returns only after every transaction that already passed the fence check has ended.
            ShardFence.set(move.source(), move.domain(), move.city(), next, ShardFence.State.FENCED, move.id());
            jdbc.update("UPDATE domain_city_route SET state = 'MIGRATING' WHERE domain_code = ? AND city_id = ?",
                    move.domain(), move.city());
            status(move.id(), "FENCED");
        });
    }

    private long switchRoute(Move move) {
        return transaction.execute(tx -> {
            var route = lockRoute(move.domain(), move.city());
            requireStatus(move, "VERIFIED");
            if (!"MIGRATING".equals(route.get("state"))) {
                throw new RoutingException("the route changed during the migration");
            }
            requireActiveTarget(move);
            long next = ((Number) route.get("routing_version")).longValue() + 1;
            // Source first: no moment exists in which both shards accept writes. Nobody can learn `next`
            // before the platform transaction commits.
            ShardFence.set(move.source(), move.domain(), move.city(), next, ShardFence.State.MOVED, move.id());
            ShardFence.set(move.target(), move.domain(), move.city(), next, ShardFence.State.OPEN, null);
            jdbc.update("UPDATE domain_city_route SET logical_shard_id = ?, state = 'ACTIVE' "
                    + "WHERE domain_code = ? AND city_id = ?", move.targetLogical(), move.domain(), move.city());
            jdbc.update("UPDATE shard_migration SET status = 'SWITCHED', finished_at = current_timestamp "
                    + "WHERE id = ?", move.id());
            return next;
        });
    }

    private void fail(Move move, String reason) {
        String status = jdbc.queryForObject("SELECT status FROM shard_migration WHERE id = ?", String.class, move.id());
        if ("SWITCHED".equals(status) || "ROLLED_BACK".equals(status)) {
            return;
        }
        try {
            status(move.id(), "FAILED");
            event(move.id(), Step.ROLLED_BACK, "failure: " + reason);
            rollback(move.id());
        } catch (RuntimeException secondary) {
            // Stays FAILED or in progress: writes stay rejected until an operator runs rollback().
            LOG.error("migration {} could not be rolled back: {}", move.id(), Failures.describe(secondary));
        }
    }

    private void requireActiveOnSource(Move move, Map<String, Object> route) {
        if (!move.sourceLogical().equals(route.get("logical_shard_id")) || !"ACTIVE".equals(route.get("state"))) {
            throw new RoutingException("the route changed during the migration");
        }
    }

    /** The share lock makes a concurrent shard state change wait for the cutover, then see the new city. */
    private void requireActiveTarget(Move move) {
        String state = jdbc.queryForObject("SELECT p.state FROM physical_shard p JOIN logical_shard l "
                + "ON l.physical_shard_id = p.id WHERE l.id = ? FOR SHARE OF p", String.class, move.targetLogical());
        if (!ShardState.ACTIVE.name().equals(state)) {
            throw new RoutingException("the target shard stopped accepting new cities during the migration: " + state);
        }
    }

    /** Called under the route lock, which rollback() also takes: a rolled back migration cannot continue. */
    private void requireStatus(Move move, String expected) {
        String actual = jdbc.queryForObject("SELECT status FROM shard_migration WHERE id = ?", String.class, move.id());
        if (!expected.equals(actual)) {
            throw new RoutingException("migration is " + actual + ", expected " + expected);
        }
    }

    private java.util.Map<String, Object> lockRoute(String domain, UUID city) {
        return jdbc.queryForMap("SELECT logical_shard_id, routing_version, state FROM domain_city_route "
                + "WHERE domain_code = ? AND city_id = ? FOR UPDATE", domain, city);
    }

    private long version(String domain, UUID city) {
        return jdbc.queryForObject("SELECT routing_version FROM domain_city_route WHERE domain_code = ? "
                + "AND city_id = ?", Long.class, domain, city);
    }

    private RegistrySnapshot.PhysicalShard shardOf(UUID logicalShardId) {
        UUID physical = jdbc.queryForObject("SELECT physical_shard_id FROM logical_shard WHERE id = ?",
                UUID.class, logicalShardId);
        return new JdbcRegistrySource(platform).load().shards().stream().filter(s -> s.id().equals(physical))
                .findFirst().orElseThrow();
    }

    private void journalStart(Move move, String status) {
        jdbc.update("INSERT INTO shard_migration (id, domain_code, city_id, source_logical_id, target_logical_id,"
                + " status) VALUES (?, ?, ?, ?, ?, ?)", move.id(), move.domain(), move.city(), move.sourceLogical(),
                move.targetLogical(), status);
    }

    private void done(Move move, Step step, String detail) {
        event(move.id(), step, detail);
        listener.accept(step);
    }

    private void status(UUID id, String status) {
        jdbc.update("UPDATE shard_migration SET status = ? WHERE id = ?", status, id);
    }

    private void event(UUID id, Step step, String detail) {
        jdbc.update("INSERT INTO shard_migration_event (migration_id, step, detail) VALUES (?, ?, ?)",
                id, step.name(), detail);
    }
}
