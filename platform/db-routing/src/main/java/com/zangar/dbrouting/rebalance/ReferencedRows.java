package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import java.sql.SQLException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.node.ObjectNode;

/**
 * Everything the city's rows need besides themselves: the reference tables, rows of other cities that the city's rows
 * point to (an old order keeps its city even when its service has since moved), and soft references. None of these
 * belong to the move, so they are only ever copied, never verified as the city's data.
 */
final class ReferencedRows {
    /** {@code overwrite}: the source is authoritative for this row; otherwise it is only inserted when absent. */
    record Copy(String table, RowStore.Row row, boolean overwrite) { }

    private record Pending(String table, String json) { }

    private static final ObjectMapper JSON = new ObjectMapper();

    private final RowStore source;
    private final TablePlan plan;
    private final Set<String> citiesOfTarget;
    private final boolean fromPrimary;
    private final Map<String, Copy> copies = new LinkedHashMap<>();
    private final Set<String> owned = new HashSet<>();
    private final Set<String> looked = new HashSet<>();
    private final Deque<Pending> queue = new ArrayDeque<>();

    ReferencedRows(RowStore source, TablePlan plan, Set<String> citiesOfTarget, boolean fromPrimary) {
        this.source = source;
        this.plan = plan;
        this.citiesOfTarget = citiesOfTarget;
        this.fromPrimary = fromPrimary;
    }

    /** {@code city} holds the city's own rows by table and key. */
    List<Copy> collect(Map<String, Map<String, RowStore.Row>> city) throws SQLException {
        city.forEach((table, rows) -> rows.forEach((key, row) -> {
            owned.add(table + key);
            queue.add(new Pending(table, row.json()));
        }));
        for (TablePlan.Reference table : plan.reference()) {
            for (var entry : source.all(source.key(table.name(), table.key())).entrySet()) {
                add(table.name(), entry.getKey(), entry.getValue(), fromPrimary);
            }
        }
        List<ShardSchema.Reference> foreignKeys = source.schema.foreignKeys();
        while (!queue.isEmpty()) {
            Pending next = queue.poll();
            JsonNode row = JSON.readTree(next.json());
            for (ShardSchema.Reference key : foreignKeys) {
                if (key.child().equals(next.table())) {
                    follow(row, key, true);
                }
            }
            for (TablePlan.SoftReference soft : plan.softReferences()) {
                if (soft.child().equals(next.table())) {
                    follow(row, new ShardSchema.Reference(soft.child(), soft.childColumns(), soft.parent(),
                            soft.parentColumns()), false);
                }
            }
        }
        return new ArrayList<>(copies.values());
    }

    private void follow(JsonNode row, ShardSchema.Reference reference, boolean foreignKey) throws SQLException {
        String parent = reference.parent();
        if (plan.reference().stream().anyMatch(r -> r.name().equals(parent))) {
            return;
        }
        ObjectNode values = JSON.createObjectNode();
        for (int i = 0; i < reference.childColumns().size(); i++) {
            JsonNode value = row.get(reference.childColumns().get(i));
            if (value == null || value.isNull()) {
                return;
            }
            values.set(reference.parentColumns().get(i), value);
        }
        boolean cityTable = plan.tables().stream().anyMatch(t -> t.name().equals(parent));
        if (!cityTable && foreignKey) {
            throw new RoutingException("rows of " + reference.child() + " reference the global table " + parent);
        }
        if (looked.add(parent + reference.parentColumns() + values)) {
            var found = source.matching(source.key(plan, parent), reference.parentColumns(), values.toString());
            for (var entry : found.entrySet()) {
                add(parent, entry.getKey(), entry.getValue(),
                        cityTable ? !targetOwns(entry.getValue()) : fromPrimary);
            }
        }
    }

    private boolean targetOwns(RowStore.Row row) {
        JsonNode city = JSON.readTree(row.json()).get("city_id");
        return city != null && !city.isNull() && citiesOfTarget.contains(city.asString());
    }

    private void add(String table, String key, RowStore.Row row, boolean overwrite) {
        if (!owned.contains(table + key)
                && copies.putIfAbsent(table + key, new Copy(table, row, overwrite)) == null) {
            queue.add(new Pending(table, row.json()));
        }
    }
}
