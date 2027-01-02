package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import javax.sql.DataSource;

/**
 * Makes the target's rows of one city equal to the source's, by primary key and row hash, and brings what those rows
 * reference. It only ever writes to the target. Rows of one table are held in memory, so very large cities need
 * batching first.
 */
final class CityDataSync {
    private final DataSource source;
    private final DataSource target;
    private final TablePlan plan;
    private final List<TablePlan.Table> tables;
    private final UUID city;

    CityDataSync(DataSource source, DataSource target, TablePlan plan, UUID city) {
        this.source = source;
        this.target = target;
        this.plan = plan;
        this.city = city;
        this.tables = new ArrayList<>(plan.tables());
        // Inbox marks travel with the city so redelivered events stay deduplicated after the move.
        if (tables.stream().noneMatch(t -> t.name().equals("event_inbox"))) {
            tables.add(new TablePlan.Table("event_inbox", "city_id = ?"));
        }
    }

    record Fingerprint(long rows, String checksum) { }

    private record Delete(RowStore.Key key, String json) { }

    private record Insert(String table, String json) { }

    private record Changes(List<Delete> deletes, List<Insert> inserts) {
        void replace(RowStore.Key key, String json) {
            deletes.add(new Delete(key, json));
            inserts.add(new Insert(key.table(), json));
        }
    }

    /** Schema problems that would make a copy lossy or weaken protection; empty when the move is possible. */
    List<String> schemaProblems() throws SQLException {
        List<String> problems = new ArrayList<>();
        try (Connection from = CitySides.open(source); Connection to = CitySides.open(target)) {
            ShardSchema a = new ShardSchema(from);
            ShardSchema b = new ShardSchema(to);
            for (String database : List.of(domainOf(from), domainOf(to))) {
                if (!database.equals(plan.domain())) {
                    problems.add("a shard belongs to domain " + database);
                }
            }
            for (TablePlan.Table table : tables) {
                checkTable(a, b, table.name(), problems);
            }
            for (TablePlan.Reference table : plan.reference()) {
                if (!a.shape(table.name()).equals(b.shape(table.name()))) {
                    problems.add(table.name() + " differs between source and target");
                } else if (table.key().isEmpty() && a.shape(table.name()).key().isEmpty()) {
                    problems.add(table.name() + " is missing or has no primary key");
                }
            }
            for (String guarded : a.guardedTables()) {
                if (tables.stream().noneMatch(t -> t.name().equals(guarded))) {
                    problems.add("city-owned table missing from the plan: " + guarded);
                }
            }
            a.unclassifiedTables().forEach(t -> problems.add("table is not classified for a city move: " + t));
        }
        return problems;
    }

    private static void checkTable(ShardSchema a, ShardSchema b, String table, List<String> problems)
            throws SQLException {
        ShardSchema.Shape shape = a.shape(table);
        if (shape.key().isEmpty()) {
            problems.add(table + " is missing or has no primary key");
            return;
        }
        if (!shape.equals(b.shape(table))) {
            problems.add(table + " differs between source and target");
            return;
        }
        if (!a.protections(table).equals(b.protections(table))) {
            problems.add(table + " has different constraints or triggers on the target");
        }
        List<String> sequences = a.sequences(table);
        if (!sequences.equals(b.sequences(table))) {
            problems.add(table + " uses a sequence on one shard only");
        } else if (sequences.stream().anyMatch(s -> !s.endsWith(":bigint"))) {
            problems.add(table + " uses a sequence too small to be shared between shards");
        }
    }

    private static String domainOf(Connection connection) throws SQLException {
        return String.join(",", Sql.strings(connection, "SELECT domain_code FROM zr_database_identity"));
    }

    /**
     * The domain's own rules ({@code city_move_blockers}) about data that must stay on one shard. They are asked of
     * the first shard only: taking a city back is always allowed.
     */
    void requireMovable() throws SQLException {
        try (Connection from = CitySides.open(source)) {
            if (Sql.strings(from, "SELECT to_regprocedure('city_move_blockers(uuid)')").getFirst() == null) {
                return;
            }
            List<String> blockers = Sql.strings(from, "SELECT city_move_blockers(?)", city);
            if (!blockers.isEmpty()) {
                throw new RoutingException("the city cannot move: " + String.join("; ", blockers));
            }
        }
    }

    /** Fails early when the target login may not import. */
    void requireImportRights() throws SQLException {
        try (Connection to = CitySides.open(target)) {
            to.setAutoCommit(false);
            CitySides.replicate(to);
            to.rollback();
        }
    }

    /**
     * Copies the difference in one target transaction under the migration's import permission. {@code fromPrimary}:
     * the source is the domain's first shard, which owns the reference tables.
     */
    void sync(UUID migrationId, boolean fromPrimary) throws SQLException {
        if (fromPrimary) {
            requireMovable();
        }
        try (Connection from = CitySides.open(source); Connection to = CitySides.open(target, migrationId)) {
            from.setTransactionIsolation(Connection.TRANSACTION_REPEATABLE_READ);
            from.setAutoCommit(false);
            to.setAutoCommit(false);
            CitySides.replicate(to);
            RowStore wanted = new RowStore(from);
            RowStore present = new RowStore(to);
            Set<String> citiesOfTarget = new HashSet<>(Sql.strings(to,
                    "SELECT city_id::text FROM route_fence WHERE domain_code = ? AND state = 'OPEN'", plan.domain()));
            Changes changes = new Changes(new ArrayList<>(), new ArrayList<>());
            Map<String, Map<String, RowStore.Row>> owned = diffCity(wanted, present, changes);
            var copies = new ReferencedRows(wanted, plan, citiesOfTarget, fromPrimary).collect(owned);
            diffCopies(present, copies, changes);
            if (fromPrimary && citiesOfTarget.isEmpty()) {
                dropExtraReferences(present, copies, changes);
            }
            apply(present, changes);
            verifyReferences(to, present.schema.foreignKeys());
            to.commit();
            from.rollback();
        }
    }

    private Map<String, Map<String, RowStore.Row>> diffCity(RowStore wanted, RowStore present, Changes changes)
            throws SQLException {
        Map<String, Map<String, RowStore.Row>> owned = new LinkedHashMap<>();
        for (TablePlan.Table table : tables) {
            RowStore.Key key = present.key(table.name(), List.of());
            var source = wanted.city(table, city);
            var target = present.city(table, city);
            owned.put(table.name(), source);
            target.forEach((id, row) -> {
                if (!source.containsKey(id)) {
                    changes.deletes().add(new Delete(key, row.json()));
                }
            });
            source.forEach((id, row) -> {
                var existing = target.get(id);
                if (existing == null || !existing.hash().equals(row.hash())) {
                    changes.replace(key, row.json());
                }
            });
        }
        return owned;
    }

    private void diffCopies(RowStore present, List<ReferencedRows.Copy> copies, Changes changes) throws SQLException {
        for (ReferencedRows.Copy copy : copies) {
            RowStore.Key key = present.key(plan, copy.table());
            RowStore.Row existing = present.find(key, copy.row().json());
            if (existing == null) {
                changes.inserts().add(new Insert(copy.table(), copy.row().json()));
            } else if (copy.overwrite() && !existing.hash().equals(copy.row().hash())) {
                changes.replace(key, copy.row().json());
            }
        }
    }

    /** A target that owns no city holds replicas only, so its reference tables mirror the primary exactly. */
    private void dropExtraReferences(RowStore present, List<ReferencedRows.Copy> copies, Changes changes)
            throws SQLException {
        for (TablePlan.Reference table : plan.reference()) {
            RowStore.Key key = present.key(table.name(), table.key());
            Set<String> keep = copies.stream().filter(c -> c.table().equals(table.name()))
                    .map(c -> c.row().json()).collect(Collectors.toSet());
            Set<String> kept = new HashSet<>();
            for (String json : keep) {
                RowStore.Row existing = present.find(key, json);
                if (existing != null) {
                    kept.add(existing.json());
                }
            }
            for (RowStore.Row row : present.all(key).values()) {
                if (!kept.contains(row.json())) {
                    changes.deletes().add(new Delete(key, row.json()));
                }
            }
        }
    }

    /** All removals first: with no triggers running there are no cascades, and unique values are free again. */
    private static void apply(RowStore present, Changes changes) throws SQLException {
        for (Delete delete : changes.deletes()) {
            present.delete(delete.key(), delete.json());
        }
        for (Insert insert : changes.inserts()) {
            present.insert(insert.table(), insert.json());
        }
    }

    /** Foreign keys were not enforced during the import, so every one of them is checked before the commit. */
    private static void verifyReferences(Connection to, List<ShardSchema.Reference> foreignKeys) throws SQLException {
        for (ShardSchema.Reference key : foreignKeys) {
            String present = key.childColumns().stream().map(c -> "c." + Sql.quote(c) + " IS NOT NULL")
                    .collect(Collectors.joining(" AND "));
            List<String> join = new ArrayList<>();
            for (int i = 0; i < key.childColumns().size(); i++) {
                join.add("p." + Sql.quote(key.parentColumns().get(i)) + " = c."
                        + Sql.quote(key.childColumns().get(i)));
            }
            if (!Sql.strings(to, "SELECT 1 FROM " + key.child() + " c WHERE " + present + " AND NOT EXISTS "
                    + "(SELECT 1 FROM " + key.parent() + " p WHERE " + String.join(" AND ", join) + ") LIMIT 1")
                    .isEmpty()) {
                throw new RoutingException("the copy would leave " + key.child() + " rows without their "
                        + key.parent() + " row");
            }
        }
    }

    /** Row count and content checksum of the city, per table. */
    Map<String, Fingerprint> fingerprints(DataSource side) throws SQLException {
        Map<String, Fingerprint> result = new LinkedHashMap<>();
        try (Connection connection = CitySides.open(side)) {
            for (TablePlan.Table table : tables) {
                List<String> row = Sql.rows(connection, "SELECT count(*), md5(coalesce(string_agg(h, '' ORDER BY h), "
                        + "'')) FROM (SELECT md5(t::text) AS h FROM " + table.name() + " t WHERE "
                        + table.cityPredicate() + ") hashed", city).getFirst();
                result.put(table.name(), new Fingerprint(Long.parseLong(row.get(0)), row.get(1)));
            }
        }
        return result;
    }

    /** Rows of city tables that no city claims: they stay where they are. */
    Map<String, Long> rowsWithoutCity() throws SQLException {
        Map<String, Long> result = new LinkedHashMap<>();
        try (Connection connection = CitySides.open(source)) {
            for (TablePlan.Table table : tables) {
                if (table.cityPredicate().equals("city_id = ?")) {
                    long rows = Long.parseLong(Sql.strings(connection, "SELECT count(*) FROM " + table.name()
                            + " WHERE city_id IS NULL").getFirst());
                    if (rows > 0) {
                        result.put(table.name(), rows);
                    }
                }
            }
        }
        return result;
    }
}
