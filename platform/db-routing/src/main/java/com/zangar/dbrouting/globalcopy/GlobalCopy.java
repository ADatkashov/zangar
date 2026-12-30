package com.zangar.dbrouting.globalcopy;

import com.zangar.dbrouting.RoutingException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import javax.sql.DataSource;

/**
 * Copies the platform-wide tables of one domain database into {@code platform_db.global_entity_copy} and reconciles
 * them (docs/database/GLOBAL_COPY.md). The source is only read. A copy row is turned back into the source table's row
 * type and compared with the md5 of the original row text, so a lossy conversion is a mismatch, not a silent change.
 * A copy that does not reconcile is rolled back.
 */
public final class GlobalCopy {
    private static final Map<String, String> MARKERS = Map.of("home", "booking_request",
            "beauty", "appointment_request");
    private static final long LOCK_KEY = 0x5A52_474C_4F42L;
    private static final int BATCH = 500;

    private final DataSource source;
    private final DataSource platform;
    private final String domain;

    public GlobalCopy(DataSource source, DataSource platform, String domain) {
        if (!MARKERS.containsKey(domain)) {
            throw new IllegalArgumentException("domain must be home or beauty");
        }
        this.source = source;
        this.platform = platform;
        this.domain = domain;
    }

    /** Makes the copy of the listed tables equal to one snapshot of the source. Repeating it changes nothing. */
    public List<TableCheck> copy(List<String> tables) {
        return session((from, to) -> {
            List<TableCheck> checks = new ArrayList<>();
            for (String table : tables) {
                Map<String, String> rows = write(from, to, table);
                checks.add(check(from, to, table, rows));
            }
            if (!checks.stream().allMatch(TableCheck::matches)) {
                throw new RoutingException("copy does not reconcile, nothing was written: " + checks);
            }
            to.commit();
            return checks;
        });
    }

    /** Compares the stored copy with the source as it is now. Tables already in the copy are checked too. */
    public List<TableCheck> verify(List<String> tables) {
        return session((from, to) -> {
            Set<String> all = new LinkedHashSet<>(tables);
            all.addAll(copiedTables(to));
            List<TableCheck> checks = new ArrayList<>();
            for (String table : all) {
                checks.add(check(from, to, table, read(from, table, null)));
            }
            return checks;
        });
    }

    /** Removes this domain's copy. The source is not touched. */
    public int discard() {
        return session((from, to) -> {
            try (PreparedStatement delete = to.prepareStatement(
                    "DELETE FROM global_entity_copy WHERE source_domain = ?")) {
                delete.setString(1, domain);
                int removed = delete.executeUpdate();
                to.commit();
                return removed;
            }
        });
    }

    private interface Work<T> {
        T run(Connection from, Connection to) throws SQLException;
    }

    private <T> T session(Work<T> work) {
        try (Connection from = source.getConnection(); Connection to = platform.getConnection()) {
            from.setAutoCommit(false);
            to.setAutoCommit(false);
            try (Statement statement = from.createStatement()) {
                // One snapshot, no writes; row security must raise rather than silently hide rows.
                statement.execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY");
                statement.execute("SET LOCAL TimeZone = 'UTC'");
                statement.execute("SET LOCAL row_security = off");
            }
            requireDomain(from);
            try (Statement statement = to.createStatement()) {
                statement.execute("SELECT pg_advisory_xact_lock(" + LOCK_KEY + ")");
            }
            try {
                return work.run(from, to);
            } finally {
                to.rollback();
                from.rollback();
            }
        } catch (SQLException e) {
            // The server message can quote row values, so only the state is passed on.
            throw new RoutingException("global copy failed, SQLSTATE " + e.getSQLState());
        }
    }

    /** A wrong SOURCE_DB_URL must not file one domain's rows under the other's name. */
    private void requireDomain(Connection from) throws SQLException {
        String marker = MARKERS.get(domain);
        boolean matches = exists(from, marker);
        if (exists(from, "zr_database_identity")) {
            try (Statement statement = from.createStatement(); ResultSet row = statement.executeQuery(
                    "SELECT domain_code FROM public.zr_database_identity")) {
                matches &= !row.next() || domain.equals(row.getString(1));
            }
        }
        if (!matches) {
            throw new RoutingException("the source database is not a " + domain + " database");
        }
    }

    private static boolean exists(Connection connection, String table) throws SQLException {
        try (PreparedStatement query = connection.prepareStatement("SELECT to_regclass(?) IS NOT NULL")) {
            query.setString(1, "public." + table);
            try (ResultSet row = query.executeQuery()) {
                return row.next() && row.getBoolean(1);
            }
        }
    }

    /** Upserts every source row and removes copies of rows the source no longer has. Returns key to row hash. */
    private Map<String, String> write(Connection from, Connection to, String table) throws SQLException {
        try (PreparedStatement upsert = to.prepareStatement("INSERT INTO global_entity_copy AS c (source_domain, "
                + "table_name, row_key, doc) VALUES (?, ?, ?::jsonb, ?::jsonb) ON CONFLICT (source_domain, "
                + "table_name, row_key) DO UPDATE SET doc = excluded.doc, copied_at = current_timestamp "
                + "WHERE c.doc IS DISTINCT FROM excluded.doc")) {
            Map<String, String> rows = read(from, table, (key, doc) -> {
                bind(upsert, table, key);
                upsert.setString(4, doc);
                upsert.addBatch();
            });
            upsert.executeBatch();
            removeStale(to, table, rows.keySet());
            return rows;
        }
    }

    private void removeStale(Connection to, String table, Set<String> live) throws SQLException {
        List<String> stale = new ArrayList<>();
        try (PreparedStatement query = select(to, "row_key::text", table); ResultSet row = query.executeQuery()) {
            while (row.next()) {
                if (!live.contains(row.getString(1))) {
                    stale.add(row.getString(1));
                }
            }
        }
        try (PreparedStatement delete = to.prepareStatement("DELETE FROM global_entity_copy WHERE source_domain = ? "
                + "AND table_name = ? AND row_key = ?::jsonb")) {
            for (String key : stale) {
                bind(delete, table, key);
                delete.addBatch();
            }
            delete.executeBatch();
        }
    }

    private void bind(PreparedStatement statement, String table, String key) throws SQLException {
        statement.setString(1, domain);
        statement.setString(2, table);
        statement.setString(3, key);
    }

    private PreparedStatement select(Connection to, String column, String table) throws SQLException {
        PreparedStatement query = to.prepareStatement("SELECT " + column + " FROM global_entity_copy "
                + "WHERE source_domain = ? AND table_name = ? ORDER BY row_key");
        query.setString(1, domain);
        query.setString(2, table);
        query.setFetchSize(BATCH);
        return query;
    }

    private Set<String> copiedTables(Connection to) throws SQLException {
        try (PreparedStatement query = to.prepareStatement("SELECT DISTINCT table_name FROM global_entity_copy "
                + "WHERE source_domain = ? ORDER BY table_name")) {
            query.setString(1, domain);
            Set<String> tables = new LinkedHashSet<>();
            try (ResultSet row = query.executeQuery()) {
                while (row.next()) {
                    tables.add(row.getString(1));
                }
            }
            return tables;
        }
    }

    private interface RowConsumer {
        void accept(String key, String doc) throws SQLException;
    }

    /** Key to md5 of the row text, optionally handing each row's JSON to {@code consumer}. */
    private Map<String, String> read(Connection from, String table, RowConsumer consumer) throws SQLException {
        String sql = "SELECT " + keyExpression(from, table) + ", md5(t::text), to_jsonb(t)::text FROM "
                + qualified(table) + " t";
        Map<String, String> rows = new HashMap<>();
        try (Statement statement = from.createStatement()) {
            statement.setFetchSize(BATCH);
            try (ResultSet row = statement.executeQuery(sql)) {
                while (row.next()) {
                    rows.put(row.getString(1), row.getString(2));
                    if (consumer != null) {
                        consumer.accept(row.getString(1), row.getString(3));
                    }
                }
            }
        }
        return rows;
    }

    private TableCheck check(Connection from, Connection to, String table, Map<String, String> expected)
            throws SQLException {
        Map<String, String> actual = new HashMap<>();
        String restore = "SELECT " + keyExpression(from, table) + ", md5(t::text) FROM jsonb_populate_recordset(NULL::"
                + qualified(table) + ", ?::jsonb) t";
        try (PreparedStatement docs = select(to, "doc::text", table); ResultSet doc = docs.executeQuery();
             PreparedStatement restored = from.prepareStatement(restore)) {
            List<String> batch = new ArrayList<>();
            boolean more = doc.next();
            while (more) {
                batch.add(doc.getString(1));
                more = doc.next();
                if (batch.size() == BATCH || !more) {
                    restored.setString(1, "[" + String.join(",", batch) + "]");
                    try (ResultSet row = restored.executeQuery()) {
                        while (row.next()) {
                            actual.put(row.getString(1), row.getString(2));
                        }
                    }
                    batch.clear();
                }
            }
        }
        int missing = (int) expected.keySet().stream().filter(k -> !actual.containsKey(k)).count();
        int extra = (int) actual.keySet().stream().filter(k -> !expected.containsKey(k)).count();
        int different = (int) expected.entrySet().stream()
                .filter(e -> actual.containsKey(e.getKey()) && !e.getValue().equals(actual.get(e.getKey()))).count();
        return new TableCheck(table, expected.size(), actual.size(), checksum(expected), checksum(actual), missing,
                extra, different);
    }

    /** The primary key as a JSON array; a table without one cannot be reconciled row by row. */
    private static String keyExpression(Connection from, String table) throws SQLException {
        try (PreparedStatement query = from.prepareStatement("SELECT string_agg('t.' || quote_ident(a.attname), ', ' "
                + "ORDER BY array_position(i.indkey::int2[], a.attnum)) FROM pg_index i JOIN pg_attribute a "
                + "ON a.attrelid = i.indrelid AND a.attnum = ANY (i.indkey) "
                + "WHERE i.indrelid = to_regclass(?) AND i.indisprimary")) {
            query.setString(1, "public." + table);
            try (ResultSet row = query.executeQuery()) {
                if (!row.next() || row.getString(1) == null) {
                    throw new RoutingException("table " + table + " is absent or has no primary key");
                }
                return "jsonb_build_array(" + row.getString(1) + ")::text";
            }
        }
    }

    private static String qualified(String table) {
        if (!table.matches("[a-z][a-z0-9_]{0,62}")) {
            throw new RoutingException("not a table name");
        }
        return "public.\"" + table + "\"";
    }

    private static String checksum(Map<String, String> rows) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            new TreeMap<>(rows).forEach((key, hash) -> digest.update((key + hash + "\n")
                    .getBytes(StandardCharsets.UTF_8)));
            return HexFormat.of().formatHex(digest.digest()).substring(0, 16);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
