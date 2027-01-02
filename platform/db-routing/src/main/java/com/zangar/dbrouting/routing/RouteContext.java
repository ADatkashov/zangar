package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.RoutingException;
import java.util.concurrent.Callable;
import java.util.function.Supplier;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * The route pinned to the current thread. It cannot change while a transaction is active, is restored after
 * every operation, and crosses threads only through the explicit {@code wrap} methods.
 */
public final class RouteContext {
    private static final ThreadLocal<ResolvedShard> CURRENT = new ThreadLocal<>();

    private RouteContext() { }

    public static ResolvedShard required() {
        ResolvedShard current = CURRENT.get();
        if (current == null) {
            throw new RoutingException.RouteContextViolation("no route is bound to this thread");
        }
        return current;
    }

    public static boolean bound() {
        return CURRENT.get() != null;
    }

    public static <T> T call(ResolvedShard route, Supplier<T> work) {
        ResolvedShard previous = CURRENT.get();
        if (TransactionSynchronizationManager.isActualTransactionActive() && !route.equals(previous)) {
            throw new RoutingException.RouteContextViolation("the route cannot change inside an active transaction");
        }
        CURRENT.set(route);
        try {
            return work.get();
        } finally {
            if (previous == null) {
                CURRENT.remove();
            } else {
                CURRENT.set(previous);
            }
        }
    }

    public static void run(ResolvedShard route, Runnable work) {
        call(route, () -> {
            work.run();
            return null;
        });
    }

    /** Captures the current route (which must exist) for execution on another thread. */
    public static Runnable wrap(Runnable task) {
        ResolvedShard captured = required();
        return () -> run(captured, task);
    }

    public static <T> Callable<T> wrap(Callable<T> task) {
        ResolvedShard captured = required();
        return () -> call(captured, () -> {
            try {
                return task.call();
            } catch (RuntimeException e) {
                throw e;
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        });
    }
}
