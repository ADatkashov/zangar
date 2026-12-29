package db.migration;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import org.flywaydb.core.api.migration.BaseJavaMigration;
import org.flywaydb.core.api.migration.Context;

/**
 * Indexes of the high-severity findings (docs/database/DATABASE_PERFORMANCE.md), built without blocking writers.
 * Java, because {@code booking_event} is partitioned: PostgreSQL has no CREATE INDEX CONCURRENTLY on a partitioned
 * table and the partition names depend on the month of V86. So each partition gets its index concurrently and is then
 * attached to an index created on the parent only.
 *
 * <p>Runs outside a transaction, so a failure leaves a failed history row that must be removed before the next run
 * (see {@code docs/database/DATABASE_PERFORMANCE.md}); the steps themselves can then be repeated. Requires
 * {@code flyway.postgresql.transactional.lock=false}, otherwise CONCURRENTLY waits for Flyway's own lock forever.
 */
public class V88__Performance_indexes extends BaseJavaMigration {
    /** The only lock that queues writers (the parent-only index) gives up quickly instead of piling up traffic. */
    private static final String SHORT_LOCK = "SET lock_timeout = '10s'";

    @Override
    public boolean canExecuteInTransaction() {
        return false;
    }

    @Override
    public void migrate(Context context) throws SQLException {
        Connection connection = context.getConnection();
        concurrently(connection, "idx_payment_intent_order", "payment_intent", "(order_id, created_at DESC)");
        concurrently(connection, "idx_booking_created", "booking_request", "(created_at DESC, id)");
        partitioned(connection, "idx_booking_event_auto_decline", "booking_event", "(booking_id) WHERE action = 'auto_decline'");
        partitioned(connection, "idx_booking_event_created", "booking_event", "(created_at)");
    }

    private static void concurrently(Connection connection, String index, String table, String definition) throws SQLException {
        // A concurrent build that failed leaves an invalid index behind, which IF NOT EXISTS would keep.
        if (!query(connection, "SELECT 1 FROM pg_index WHERE indexrelid = to_regclass(?) AND NOT indisvalid", index).isEmpty()) {
            execute(connection, "DROP INDEX CONCURRENTLY " + index);
        }
        execute(connection, "CREATE INDEX CONCURRENTLY IF NOT EXISTS " + index + " ON " + table + " " + definition);
    }

    private static void partitioned(Connection connection, String index, String table, String definition) throws SQLException {
        execute(connection, SHORT_LOCK);
        execute(connection, "CREATE INDEX IF NOT EXISTS " + index + " ON ONLY " + table + " " + definition);
        execute(connection, "RESET lock_timeout");
        // Partitions without an index under this parent; ones created from now on get theirs from PostgreSQL.
        List<String> missing = query(connection, "SELECT c.relname FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid"
                + " WHERE i.inhparent = to_regclass(?) AND NOT EXISTS (SELECT 1 FROM pg_inherits ii JOIN pg_index x ON x.indexrelid = ii.inhrelid"
                + " WHERE ii.inhparent = to_regclass(?) AND x.indrelid = c.oid) ORDER BY c.relname", table, index);
        for (String partition : missing) {
            String child = index + partition.substring(table.length());
            concurrently(connection, child, partition, definition);
            execute(connection, SHORT_LOCK);
            execute(connection, "ALTER INDEX " + index + " ATTACH PARTITION " + child);
            execute(connection, "RESET lock_timeout");
        }
    }

    private static void execute(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement()) {
            statement.execute(sql);
        }
    }

    private static List<String> query(Connection connection, String sql, String... parameters) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) statement.setString(i + 1, parameters[i]);
            try (ResultSet rows = statement.executeQuery()) {
                List<String> first = new ArrayList<>();
                while (rows.next()) first.add(rows.getString(1));
                return first;
            }
        }
    }
}
