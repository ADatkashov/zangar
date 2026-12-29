package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.TransactionParticipation;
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
    private final DataSource dataSource;

    public RoutedExecutor(ShardRouter router, DataSource routingDataSource) {
        this(router, routingDataSource, new DataSourceTransactionManager(routingDataSource));
    }

    public RoutedExecutor(ShardRouter router, DataSource routingDataSource, PlatformTransactionManager manager) {
        this.router = router;
        this.transaction = new TransactionTemplate(manager);
        this.jdbc = new JdbcTemplate(routingDataSource);
        this.dataSource = routingDataSource;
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
            ResolvedShard pinned = RouteContext.required();
            if (!pinned.key().equals(key)) {
                throw new RoutingException.RouteContextViolation("the route cannot change inside a transaction");
            }
            if (!TransactionParticipation.includes(dataSource)) {
                throw new RoutingException.RouteContextViolation("the active transaction uses another data source");
            }
            return fenced(pinned, () -> checked(key, access, work));
        }
        ResolvedShard route = router.resolve(key, access);
        return fenced(route,
                () -> RouteContext.call(route, () -> transaction.execute(tx -> checked(key, access, work))));
    }

    private <T> T checked(RouteKey key, Access access, Supplier<T> work) {
        if (access == Access.READ) {
            jdbc.query("SELECT zr_assert_read(?, ?)", rs -> { }, key.domain(), key.cityId());
        }
        return work.get();
    }

    private <T> T fenced(ResolvedShard route, Supplier<T> operation) {
        try {
            return operation.get();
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
