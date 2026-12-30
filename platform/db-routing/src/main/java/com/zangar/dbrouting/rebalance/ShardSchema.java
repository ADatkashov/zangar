package com.zangar.dbrouting.rebalance;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Catalog facts of one shard: table shapes, references and what a copy must preserve. */
final class ShardSchema {
    /** {@code identityAlways} columns need OVERRIDING SYSTEM VALUE when their value is copied. */
    record Shape(List<String> columns, List<String> key, boolean identityAlways) { }

    record Reference(String child, List<String> childColumns, String parent, List<String> parentColumns) { }

    private final Connection connection;
    private final Map<String, Shape> shapes = new HashMap<>();
    private List<Reference> foreignKeys;

    ShardSchema(Connection connection) {
        this.connection = connection;
    }

    Shape shape(String table) throws SQLException {
        Shape known = shapes.get(table);
        if (known != null) {
            return known;
        }
        List<String> columns = Sql.strings(connection, "SELECT a.attname FROM pg_attribute a WHERE a.attrelid = "
                + "to_regclass(?) AND a.attnum > 0 AND NOT a.attisdropped AND a.attgenerated = '' "
                + "ORDER BY a.attname", table);
        List<String> key = Sql.strings(connection, "SELECT a.attname FROM pg_index i JOIN pg_attribute a ON "
                + "a.attrelid = i.indrelid AND a.attnum = ANY (i.indkey) WHERE i.indrelid = to_regclass(?) "
                + "AND i.indisprimary ORDER BY a.attname", table);
        boolean identity = !Sql.strings(connection, "SELECT attname FROM pg_attribute WHERE attrelid = "
                + "to_regclass(?) AND attidentity = 'a'", table).isEmpty();
        Shape shape = new Shape(columns, key, identity);
        shapes.put(table, shape);
        return shape;
    }

    /** Foreign keys of the schema, without the copies PostgreSQL keeps per partition. */
    List<Reference> foreignKeys() throws SQLException {
        if (foreignKeys == null) {
            foreignKeys = new ArrayList<>();
            for (List<String> row : Sql.rows(connection, "SELECT c.relname, " + columns("conrelid", "conkey")
                    + ", p.relname, " + columns("confrelid", "confkey") + " FROM pg_constraint k "
                    + "JOIN pg_class c ON c.oid = k.conrelid JOIN pg_class p ON p.oid = k.confrelid "
                    + "WHERE k.contype = 'f' AND k.conparentid = 0 AND k.connamespace = 'public'::regnamespace")) {
                foreignKeys.add(new Reference(row.get(0), List.of(row.get(1).split(",")), row.get(2),
                        List.of(row.get(3).split(","))));
            }
        }
        return foreignKeys;
    }

    private static String columns(String relation, String numbers) {
        return "(SELECT string_agg(a.attname, ',' ORDER BY n.i) FROM unnest(k." + numbers
                + ") WITH ORDINALITY n(num, i) JOIN pg_attribute a ON a.attrelid = k." + relation
                + " AND a.attnum = n.num)";
    }

    /** Sequences filling columns of the table, as "column:sequence:type". */
    List<String> sequences(String table) throws SQLException {
        return Sql.strings(connection, "SELECT a.attname || ':' || s.seqrelid::regclass::text || ':' || "
                + "format_type(s.seqtypid, NULL) FROM pg_sequence s JOIN LATERAL ("
                + "SELECT d.adrelid AS rel, d.adnum AS num FROM pg_depend p JOIN pg_attrdef d ON d.oid = p.objid "
                + "WHERE p.classid = 'pg_attrdef'::regclass AND p.refclassid = 'pg_class'::regclass "
                + "AND p.refobjid = s.seqrelid UNION SELECT p.refobjid, p.refobjsubid::smallint FROM pg_depend p "
                + "WHERE p.classid = 'pg_class'::regclass AND p.objid = s.seqrelid AND p.deptype = 'i') u ON true "
                + "JOIN pg_attribute a ON a.attrelid = u.rel AND a.attnum = u.num "
                + "WHERE u.rel = to_regclass(?) ORDER BY 1", table);
    }

    /** What must be equal on both shards for protection to survive the move: constraints, unique indexes, triggers. */
    List<String> protections(String table) throws SQLException {
        return Sql.strings(connection, "SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conrelid = "
                + "to_regclass(?) AND contype IN ('c', 'f', 'p', 'u', 'x') UNION ALL "
                + "SELECT regexp_replace(pg_get_indexdef(indexrelid), 'INDEX \\S+ ON', 'INDEX ON') FROM pg_index "
                + "WHERE indrelid = to_regclass(?) AND indisunique UNION ALL SELECT tgname || ':' || tgenabled::text "
                + "FROM pg_trigger WHERE tgrelid = to_regclass(?) AND NOT tgisinternal ORDER BY 1",
                table, table, table);
    }

    List<String> guardedTables() throws SQLException {
        return Sql.strings(connection, "SELECT c.relname FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid "
                + "WHERE t.tgname IN ('zr_fence', 'zz_city_move_guard') AND NOT c.relispartition "
                + "AND c.relnamespace = 'public'::regnamespace");
    }

    /** Tables the domain's catalog does not classify; empty for a schema without a catalog. */
    List<String> unclassifiedTables() throws SQLException {
        if (Sql.strings(connection, "SELECT to_regprocedure('city_move_catalog()')").getFirst() == null) {
            return List.of();
        }
        return Sql.strings(connection, "SELECT c.relname FROM pg_class c WHERE c.relnamespace = "
                + "'public'::regnamespace AND c.relkind IN ('r', 'p') AND NOT c.relispartition "
                + "AND c.relname NOT LIKE 'flyway\\_%' AND c.relname NOT IN "
                + "(SELECT table_name FROM city_move_catalog()) ORDER BY 1");
    }
}
