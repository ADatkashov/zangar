package com.zangar.dbrouting.routing;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import org.springframework.jdbc.datasource.AbstractDataSource;

/**
 * Data source that follows {@link RouteContext}. Every checkout stamps the session with the route and its
 * version, which the shard's fence triggers compare on each write.
 */
public final class RoutingDataSource extends AbstractDataSource {
    private final ShardPools pools;

    public RoutingDataSource(ShardPools pools) {
        this.pools = pools;
    }

    @Override
    public Connection getConnection() throws SQLException {
        ResolvedShard route = RouteContext.required();
        Connection connection = pools.connection(route.shard());
        try (PreparedStatement stamp = connection.prepareStatement("SELECT set_config('zr.domain', ?, false),"
                + " set_config('zr.city', ?, false), set_config('zr.version', ?, false),"
                + " set_config('zr.migration', '', false)")) {
            stamp.setString(1, route.key().domain());
            stamp.setString(2, route.key().cityId().toString());
            stamp.setString(3, Long.toString(route.routingVersion()));
            stamp.execute();
            return connection;
        } catch (SQLException e) {
            connection.close();
            throw pools.unreachable(route.shard(), e);
        }
    }

    /** Credentials come from the registry's secret references only. */
    @Override
    public Connection getConnection(String username, String password) throws SQLException {
        throw new SQLException("explicit credentials are not supported by the routing data source");
    }
}
