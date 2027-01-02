package com.zangar.dbrouting.rebalance;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

/** Reads and writes rows of one shard as JSON, identified by a key. */
final class RowStore {
    record Row(String hash, String json) { }

    /** Key columns of a table; declared keys may hold nulls, primary keys never do. */
    record Key(String table, List<String> columns, boolean nullable) { }

    private final Connection connection;
    final ShardSchema schema;

    RowStore(Connection connection) {
        this.connection = connection;
        this.schema = new ShardSchema(connection);
    }

    Key key(String table, List<String> declared) throws SQLException {
        return declared.isEmpty() ? new Key(table, schema.shape(table).key(), false) : new Key(table, declared, true);
    }

    Key key(TablePlan plan, String table) throws SQLException {
        return key(table, plan.reference().stream().filter(r -> r.name().equals(table))
                .map(TablePlan.Reference::key).findFirst().orElse(List.of()));
    }

    /** Rows of the city, by key. */
    Map<String, Row> city(TablePlan.Table table, UUID city) throws SQLException {
        return read(key(table.name(), List.of()), " WHERE " + table.cityPredicate(), city);
    }

    Map<String, Row> all(Key key) throws SQLException {
        return read(key, "");
    }

    /** Rows whose {@code columns} equal those of the JSON object. */
    Map<String, Row> matching(Key key, List<String> columns, String values) throws SQLException {
        return read(key, ", " + record(key.table()) + " WHERE " + match(columns, false), values);
    }

    /** The row with the key of {@code json}, or null. */
    Row find(Key key, String json) throws SQLException {
        return read(key, ", " + record(key.table()) + " WHERE " + match(key.columns(), key.nullable()), json)
                .values().stream().findFirst().orElse(null);
    }

    void delete(Key key, String json) throws SQLException {
        Sql.execute(connection, "DELETE FROM " + key.table() + " t USING " + record(key.table()) + " WHERE "
                + match(key.columns(), key.nullable()), json);
    }

    void insert(String table, String json) throws SQLException {
        ShardSchema.Shape shape = schema.shape(table);
        String columns = shape.columns().stream().map(Sql::quote).collect(Collectors.joining(", "));
        Sql.execute(connection, "INSERT INTO " + table + " (" + columns + ")"
                + (shape.identityAlways() ? " OVERRIDING SYSTEM VALUE" : "") + " SELECT " + columns
                + " FROM " + record(table), json);
    }

    private Map<String, Row> read(Key key, String rest, Object... parameters) throws SQLException {
        String id = "jsonb_build_array(" + key.columns().stream().map(c -> "t." + Sql.quote(c))
                .collect(Collectors.joining(", ")) + ")::text";
        Map<String, Row> result = new LinkedHashMap<>();
        for (List<String> row : Sql.rows(connection, "SELECT " + id + ", md5(t::text), to_jsonb(t)::text FROM "
                + key.table() + " t" + rest, parameters)) {
            result.put(row.get(0), new Row(row.get(1), row.get(2)));
        }
        return result;
    }

    private static String record(String table) {
        return "jsonb_populate_record(NULL::" + table + ", ?::jsonb) k";
    }

    private static String match(List<String> columns, boolean nullable) {
        String equals = nullable ? " IS NOT DISTINCT FROM " : " = ";
        return columns.stream().map(c -> "t." + Sql.quote(c) + equals + "k." + Sql.quote(c))
                .collect(Collectors.joining(" AND "));
    }
}
