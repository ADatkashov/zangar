package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.RoutingException;
import java.sql.SQLException;
import java.util.function.Supplier;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Entry point for domain code: resolve, pin, run in one local transaction on that shard. A shard fence
 * rejection becomes {@link RoutingException.StaleRoute} and invalidates the cache; the caller may retry the
 * whole operation. Nothing is retried automatically.
 */
public final class RoutedExecutor {
    private static final String FENCE_SQLSTATE = "ZR001";

    private final ShardRouter router;
    private final TransactionTemplate transaction;
    private final JdbcTemplate jdbc;

    public RoutedExecutor(ShardRouter router, DataSource routingDataSource) {
        this(router, routingDataSource, new DataSourceTransactionManager(routingDataSource));
    }

    public RoutedExecutor(ShardRouter router, DataSource routingDataSource, PlatformTransactionManager manager) {
        this.router = router;
        this.transaction = new TransactionTemplate(manager);
        this.jdbc = new JdbcTemplate(routingDataSource);
    }

    public <T> T write(RouteKey key, Supplier<T> work) {
        return execute(key, Access.WRITE, work);
    }

    public <T> T read(RouteKey key, Supplier<T> work) {
        return execute(key, Access.READ, work);
    }

    private <T> T execute(RouteKey key, Access access, Supplier<T> work) {
        if (TransactionSynchronizationManager.isActualTransactionActive()) {
            // Joining is allowed for the same key only; resolving again could move the pinned version.
            if (!RouteContext.required().key().equals(key)) {
                throw new RoutingException.RouteContextViolation("the route cannot change inside a transaction");
            }
            return work.get();
        }
        ResolvedShard route = router.resolve(key, access);
        try {
            return RouteContext.call(route, () -> transaction.execute(tx -> {
                if (access == Access.READ) {
                    jdbc.query("SELECT zr_assert_read(?, ?)", rs -> { }, key.domain(), key.cityId());
                }
                return work.get();
            }));
        } catch (RuntimeException e) {
            if (fenceRejected(e)) {
                router.invalidate();
                throw new RoutingException.StaleRoute("shard rejected route v" + route.routingVersion(), e);
            }
            throw e;
        }
    }

    public static boolean fenceRejected(Throwable error) {
        for (Throwable cause = error; cause != null; cause = cause.getCause()) {
            if (cause instanceof SQLException sql && FENCE_SQLSTATE.equals(sql.getSQLState())) {
                return true;
            }
        }
        return false;
    }
}
