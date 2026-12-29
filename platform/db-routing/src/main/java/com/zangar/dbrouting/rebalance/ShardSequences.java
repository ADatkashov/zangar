package com.zangar.dbrouting.rebalance;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.LinkedHashSet;
import java.util.Set;
import javax.sql.DataSource;

/**
 * Keeps ids unique and increasing across shards: each shard of a domain takes every {@value #SLOTS}th value, offset by
 * its slot, and both shards of a move continue above everything either has issued. Values issued before the first move
 * stay below that floor, so no shard can issue them again.
 */
final class ShardSequences {
    static final int SLOTS = 64;

    private ShardSequences() { }

    static void align(DataSource source, int sourceSlot, DataSource target, int targetSlot, TablePlan plan)
            throws SQLException {
        try (Connection from = source.getConnection(); Connection to = target.getConnection()) {
            Set<String> sequences = new LinkedHashSet<>();
            ShardSchema schema = new ShardSchema(from);
            for (TablePlan.Table table : plan.tables()) {
                for (String found : schema.sequences(table.name())) {
                    sequences.add(found.split(":")[1]);
                }
            }
            for (String sequence : sequences) {
                long floor = last(to, sequence);
                floor = interleave(from, sequence, sourceSlot, floor);
                interleave(to, sequence, targetSlot, floor);
            }
        }
    }

    private static long last(Connection connection, String sequence) throws SQLException {
        return Long.parseLong(Sql.strings(connection, "SELECT last_value FROM " + sequence).getFirst());
    }

    /** ALTER holds off concurrent nextval until commit; returns the highest value this shard has reached. */
    private static long interleave(Connection connection, String sequence, int slot, long floor) throws SQLException {
        connection.setAutoCommit(false);
        try {
            Sql.execute(connection, "ALTER SEQUENCE " + sequence + " INCREMENT BY " + SLOTS);
            long reached = Math.max(floor, last(connection, sequence));
            long next = (reached / SLOTS + 1) * SLOTS + slot;
            Sql.execute(connection, "SELECT setval(?::regclass, ?, false)", sequence, next);
            connection.commit();
            return reached;
        } catch (SQLException e) {
            connection.rollback();
            throw e;
        } finally {
            connection.setAutoCommit(true);
        }
    }
}
