package com.zangar.dbrouting.rebalance;

import com.zangar.dbrouting.RoutingException;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.UUID;
import javax.sql.DataSource;

/**
 * One orchestrator per city: a session lock on the platform database, gone with the process that held it. rollback()
 * does not take it, so an operator can always stop a running move.
 */
final class CityMoveLock implements AutoCloseable {
    private static final String KEY = "hashtextextended('city-move:' || ? || ':' || ?, 0)";

    private final Connection connection;
    private final String domain;
    private final String city;

    private CityMoveLock(Connection connection, String domain, String city) {
        this.connection = connection;
        this.domain = domain;
        this.city = city;
    }

    static CityMoveLock acquire(DataSource platform, String domain, UUID city) {
        try {
            Connection connection = platform.getConnection();
            CityMoveLock lock = new CityMoveLock(connection, domain, city.toString());
            if (!"t".equals(Sql.strings(connection, "SELECT pg_try_advisory_lock(" + KEY + ")", domain, lock.city)
                    .getFirst())) {
                connection.close();
                throw new RoutingException("another orchestrator is moving this city");
            }
            return lock;
        } catch (SQLException e) {
            throw new RoutingException("cannot lock the city for a move: " + Failures.describe(e), e);
        }
    }

    @Override
    public void close() {
        try (connection) {
            Sql.execute(connection, "SELECT pg_advisory_unlock(" + KEY + ")", domain, city);
        } catch (SQLException e) {
            throw new RoutingException("cannot release the city move lock: " + Failures.describe(e), e);
        }
    }
}
