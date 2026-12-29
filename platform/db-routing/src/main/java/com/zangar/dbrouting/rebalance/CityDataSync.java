package com.zangar.dbrouting.rebalance;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Savepoint;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import javax.sql.DataSource;

/**
 * Makes the target's rows of one city equal to the source's, by primary key and row hash. It only ever
 * writes to the target. Rows of one table are held in memory, so very large cities need batching first.
 */
final class CityDataSync {
    private static final String FOREIGN_KEY_VIOLATION = "23503";

    private final DataSource source;
    private final DataSource target;
    private final List<TablePlan.Table> tables;
    private final UUID city;

    CityDataSync(DataSource source, DataSource target, TablePlan plan, UUID city) {
        this.source = source;
        this.target = target;
        this.city = city;
        this.tables = new ArrayList<>(plan.tables());
        // Inbox marks travel with the city so redelivered events stay deduplicated after the move.
        this.tables.add(new TablePlan.Table("event_inbox", "city_id = ?"));
    }

    record Fingerprint(long rows, String checksum) { }

    private record Row(String hash, String json) { }

    private record Shape(List<String> columns, List<String> key) { }

    /** Schema problems that would make a copy lossy; empty when the move is possible. */
    List<String> schemaProblems() throws SQLException {
        List<String> problems = new ArrayList<>();
        try (Connection from = open(source, null); Connection to = open(target, null)) {
            for (TablePlan.Table table : tables) {
                Shape a = shape(from, table.name());
                Shape b = shape(to, table.name());
                if (a.key().isEmpty()) {
                    problems.add(table.name() + " is missing or has no primary key");
                } else if (!a.equals(b)) {
                    problems.add(table.name() + " differs between source and target");
                }
                if (usesSequence(from, table.name()) || usesSequence(to, table.name())) {
                    problems.add(table.name() + " uses a per-database sequence; ids would collide after the move");
                }
            }
            for (String guarded : strings(from, "SELECT c.relname FROM pg_trigger t JOIN pg_class c "
                    + "ON c.oid = t.tgrelid WHERE t.tgname = 'zr_fence' AND NOT c.relispartition")) {
                if (tables.stream().noneMatch(t -> t.name().equals(guarded))) {
                    problems.add("city-owned table missing from the plan: " + guarded);
                }
            }
        }
        return problems;
    }

    /** Copies the difference in one target transaction under the migration's import permission. */
    void sync(UUID migrationId) throws SQLException {
        try (Connection from = open(source, null); Connection to = open(target, migrationId)) {
            from.setTransactionIsolation(Connection.TRANSACTION_REPEATABLE_READ);
            from.setAutoCommit(false);
            to.setAutoCommit(false);
            List<Map<String, Row>> wanted = new ArrayList<>();
            List<Map<String, Row>> present = new ArrayList<>();
            List<Shape> shapes = new ArrayList<>();
            for (TablePlan.Table table : tables) {
                Shape shape = shape(from, table.name());
                shapes.add(shape);
                wanted.add(rows(from, table, shape));
                present.add(rows(to, table, shape));
            }
            apply(to, shapes, wanted, present);
            to.commit();
            from.rollback();
        }
    }

    /**
     * Stale rows go first so their unique values are free. If a retained row still references a parent that
     * is going away, the difference is applied the other way round, so it is repointed before the delete.
     */
    private void apply(Connection to, List<Shape> shapes, List<Map<String, Row>> wanted,
                       List<Map<String, Row>> present) throws SQLException {
        Savepoint start = to.setSavepoint();
        try {
            deleteStale(to, shapes, wanted, present);
            upsertChanged(to, shapes, wanted, present);
        } catch (SQLException e) {
            if (!FOREIGN_KEY_VIOLATION.equals(e.getSQLState())) {
                throw e;
            }
            to.rollback(start);
            upsertChanged(to, shapes, wanted, present);
            deleteStale(to, shapes, wanted, present);
        }
    }

    private void deleteStale(Connection to, List<Shape> shapes, List<Map<String, Row>> wanted,
                             List<Map<String, Row>> present) throws SQLException {
        for (int i = tables.size() - 1; i >= 0; i--) {
            for (var entry : present.get(i).entrySet()) {
                if (!wanted.get(i).containsKey(entry.getKey())) {
                    delete(to, tables.get(i).name(), shapes.get(i), entry.getValue().json());
                }
            }
        }
    }

    private void upsertChanged(Connection to, List<Shape> shapes, List<Map<String, Row>> wanted,
                               List<Map<String, Row>> present) throws SQLException {
        for (int i = 0; i < tables.size(); i++) {
            for (var entry : wanted.get(i).entrySet()) {
                Row existing = present.get(i).get(entry.getKey());
                if (existing == null || !existing.hash().equals(entry.getValue().hash())) {
                    upsert(to, tables.get(i).name(), shapes.get(i), entry.getValue().json());
                }
            }
        }
    }

    Map<String, Fingerprint> fingerprints(DataSource side) throws SQLException {
        Map<String, Fingerprint> result = new LinkedHashMap<>();
        try (Connection connection = open(side, null)) {
            for (TablePlan.Table table : tables) {
                String sql = "SELECT count(*), md5(coalesce(string_agg(h, '' ORDER BY h), '')) FROM (SELECT md5(t::text)"
                        + " AS h FROM " + table.name() + " t WHERE " + table.cityPredicate() + ") hashed";
                try (PreparedStatement statement = connection.prepareStatement(sql)) {
                    statement.setObject(1, city);
                    try (ResultSet rows = statement.executeQuery()) {
                        rows.next();
                        result.put(table.name(), new Fingerprint(rows.getLong(1), rows.getString(2)));
                    }
                }
            }
        }
        return result;
    }

    /** UTC and a fixed extra_float_digits make row text comparable across servers. */
    private static Connection open(DataSource side, UUID migrationId) throws SQLException {
        Connection connection = side.getConnection();
        try (PreparedStatement statement = connection.prepareStatement(
                "SELECT set_config('TimeZone', 'UTC', false), set_config('extra_float_digits', '1', false),"
                        + " set_config('zr.migration', ?, false)")) {
            statement.setString(1, migrationId == null ? "" : migrationId.toString());
            statement.execute();
            return connection;
        } catch (SQLException | RuntimeException e) {
            try {
                connection.close();
            } catch (SQLException secondary) {
                e.addSuppressed(secondary);
            }
            throw e;
        }
    }

    private static boolean usesSequence(Connection connection, String table) throws SQLException {
        return !strings(connection, "SELECT attname FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid = "
                + "a.attrelid AND d.adnum = a.attnum WHERE a.attrelid = to_regclass('" + table
                + "') AND a.attnum > 0 AND NOT a.attisdropped AND (a.attidentity <> '' OR "
                + "pg_get_expr(d.adbin, d.adrelid) LIKE 'nextval(%')").isEmpty();
    }

    private Map<String, Row> rows(Connection connection, TablePlan.Table table, Shape shape) throws SQLException {
        String key = "jsonb_build_array(" + String.join(", ", shape.key().stream().map(c -> "t." + quote(c)).toList())
                + ")::text";
        String sql = "SELECT " + key + ", md5(t::text), to_jsonb(t)::text FROM " + table.name() + " t WHERE "
                + table.cityPredicate();
        Map<String, Row> result = new LinkedHashMap<>();
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setObject(1, city);
            try (ResultSet rows = statement.executeQuery()) {
                while (rows.next()) {
                    result.put(rows.getString(1), new Row(rows.getString(2), rows.getString(3)));
                }
            }
        }
        return result;
    }

    private static void upsert(Connection connection, String table, Shape shape, String json) throws SQLException {
        String columns = String.join(", ", shape.columns().stream().map(CityDataSync::quote).toList());
        List<String> updates = shape.columns().stream().filter(c -> !shape.key().contains(c))
                .map(c -> quote(c) + " = excluded." + quote(c)).toList();
        execute(connection, "INSERT INTO " + table + " (" + columns + ") SELECT " + columns
                + " FROM jsonb_populate_record(NULL::" + table + ", ?::jsonb) ON CONFLICT ("
                + String.join(", ", shape.key().stream().map(CityDataSync::quote).toList()) + ") "
                + (updates.isEmpty() ? "DO NOTHING" : "DO UPDATE SET " + String.join(", ", updates)), json);
    }

    private static void delete(Connection connection, String table, Shape shape, String json) throws SQLException {
        List<String> match = shape.key().stream().map(c -> "t." + quote(c) + " = k." + quote(c)).toList();
        execute(connection, "DELETE FROM " + table + " t USING jsonb_populate_record(NULL::" + table
                + ", ?::jsonb) k WHERE " + String.join(" AND ", match), json);
    }

    private static void execute(Connection connection, String sql, String json) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, json);
            statement.executeUpdate();
        }
    }

    private static Shape shape(Connection connection, String table) throws SQLException {
        List<String> columns = strings(connection, "SELECT a.attname FROM pg_attribute a WHERE a.attrelid = "
                + "to_regclass('" + table + "') AND a.attnum > 0 AND NOT a.attisdropped AND a.attgenerated = '' "
                + "ORDER BY a.attname");
        List<String> key = strings(connection, "SELECT a.attname FROM pg_index i JOIN pg_attribute a ON a.attrelid = "
                + "i.indrelid AND a.attnum = ANY (i.indkey) WHERE i.indrelid = to_regclass('" + table
                + "') AND i.indisprimary ORDER BY a.attname");
        return new Shape(columns, key);
    }

    private static List<String> strings(Connection connection, String sql) throws SQLException {
        List<String> result = new ArrayList<>();
        try (PreparedStatement statement = connection.prepareStatement(sql);
             ResultSet rows = statement.executeQuery()) {
            while (rows.next()) {
                result.add(rows.getString(1));
            }
        }
        return result;
    }

    private static String quote(String identifier) {
        return '"' + identifier.replace("\"", "\"\"") + '"';
    }
}
