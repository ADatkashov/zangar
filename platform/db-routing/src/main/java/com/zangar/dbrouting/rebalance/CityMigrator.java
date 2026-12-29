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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Moves one city of one domain between two shards. Writes to the city are rejected from the fence until the
 * switch (this is not zero downtime). Source rows are never deleted. Every step is journalled in
 * {@code shard_migration}; a failure before the switch rolls the route back to the source.
 */
public final class CityMigrator {
    public enum Step { PREFLIGHT, INITIAL_COPY, FENCED, FINAL_SYNC, VERIFIED, SWITCHED, ROLLED_BACK }

    public record Request(TablePlan plan, UUID cityId, UUID targetLogicalShardId, boolean dryRun,
                          boolean replaceTargetRows) { }

    public record Result(UUID migrationId, Step reached, Map<String, Long> rows, long routingVersion) { }

    private final DataSource platform;
    private final ShardConnector shards;
    private final JdbcTemplate jdbc;
    private final TransactionTemplate transaction;
    private final Consumer<Step> listener;

    private record Move(UUID id, String domain, UUID city, UUID sourceLogical, UUID targetLogical,
                        DataSource source, DataSource target) { }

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
        CityDataSync sync = new CityDataSync(move.source(), move.target(), request.plan(), request.cityId());
        Map<String, Long> rows = preflight(sync, move, request.replaceTargetRows());
        if (request.dryRun()) {
            journalStart(move, "DRY_RUN");
            event(move.id(), Step.PREFLIGHT, "dry run, rows to move: " + rows);
            return new Result(move.id(), Step.PREFLIGHT, rows, version(domain, request.cityId()));
        }
        // Preflight ran unlocked: claim the city only if it still lives on the source.
        transaction.executeWithoutResult(tx -> {
            requireActiveOnSource(move, lockRoute(domain, move.city()));
            journalStart(move, "COPYING");
        });
        try {
            event(move.id(), Step.PREFLIGHT, "rows to move: " + rows);
            listener.accept(Step.PREFLIGHT);
            ShardFence.set(move.target(), domain, move.city(), version(domain, move.city()),
                    ShardFence.State.IMPORTING, move.id());
            sync.sync(move.id());
            done(move, Step.INITIAL_COPY, "initial copy complete");

            fenceSource(move);
            done(move, Step.FENCED, "source fenced, route MIGRATING");

            sync.sync(move.id());
            done(move, Step.FINAL_SYNC, "final sync complete");

            var expected = sync.fingerprints(move.source());
            var actual = sync.fingerprints(move.target());
            if (!expected.equals(actual)) {
                throw new RoutingException("verification failed: source " + expected + " target " + actual);
            }
            if (jdbc.update("UPDATE shard_migration SET status = 'VERIFIED' WHERE id = ? AND status = 'FENCED'",
                    move.id()) != 1) {
                throw new RoutingException("the migration was rolled back during verification");
            }
            done(move, Step.VERIFIED, "row counts and checksums match: " + actual);

            long version = switchRoute(move);
            event(move.id(), Step.SWITCHED, "route switched at v" + version);
            listener.accept(Step.SWITCHED);
            return new Result(move.id(), Step.SWITCHED, rows, version);
        } catch (SQLException | RuntimeException failure) {
            fail(move, failure);
            throw new RoutingException("city migration " + move.id() + " failed: " + failure.getMessage(), failure);
        }
    }

    /** Also finishes a migration whose orchestrator died. Refused once the route has been switched. */
    public void rollback(UUID migrationId) {
        var row = jdbc.queryForMap("SELECT * FROM shard_migration WHERE id = ?", migrationId);
        if (List.of("SWITCHED", "DRY_RUN", "ROLLED_BACK").contains((String) row.get("status"))) {
            throw new RoutingException("migration " + migrationId + " cannot be rolled back from "
                    + row.get("status") + "; after a switch, migrate the city back instead");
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

    private void fail(Move move, Exception failure) {
        String status = jdbc.queryForObject("SELECT status FROM shard_migration WHERE id = ?", String.class, move.id());
        if ("SWITCHED".equals(status) || "ROLLED_BACK".equals(status)) {
            return;
        }
        try {
            status(move.id(), "FAILED");
            event(move.id(), Step.ROLLED_BACK, "failure: " + failure.getMessage());
            rollback(move.id());
        } catch (RuntimeException secondary) {
            // Stays FAILED or in progress: writes stay rejected until an operator runs rollback().
            failure.addSuppressed(secondary);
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
