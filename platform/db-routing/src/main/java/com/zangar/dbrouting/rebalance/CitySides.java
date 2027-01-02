package com.zangar.dbrouting.rebalance;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.UUID;
import javax.sql.DataSource;

/** Connections of a city move. UTC and a fixed extra_float_digits make row text comparable across servers. */
final class CitySides {
    private CitySides() { }

    static Connection open(DataSource side) throws SQLException {
        return open(side, null);
    }

    static Connection open(DataSource side, UUID migrationId) throws SQLException {
        Connection connection = side.getConnection();
        try {
            Sql.execute(connection, "SELECT set_config('TimeZone', 'UTC', false), "
                    + "set_config('extra_float_digits', '1', false), set_config('zr.migration', ?, false)",
                    migrationId == null ? "" : migrationId.toString());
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

    /**
     * For the importing transaction only: copying history must not run the application's triggers (pushes, realtime,
     * append-only guards, city derivation), so rows arrive exactly as they are. It also skips foreign key and fence
     * triggers, which is why the sync verifies references itself. Needs SET on session_replication_role.
     */
    static void replicate(Connection connection) throws SQLException {
        Sql.execute(connection, "SET LOCAL session_replication_role = replica");
    }
}
