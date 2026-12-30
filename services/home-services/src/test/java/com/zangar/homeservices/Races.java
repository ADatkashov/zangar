package com.zangar.homeservices;

import java.sql.Connection;
import java.sql.DriverManager;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/**
 * Concurrency harness. {@link #parallel} releases real threads from a barrier; {@link #queued} and {@link #whileHeld}
 * additionally hold a row lock so that a chosen interleaving happens every time, observed through pg_blocking_pids
 * instead of sleeping.
 */
final class Races {
    private static final int TIMEOUT_SECONDS = 30;

    private Races() {}

    record Reply(int status, String body) {}

    static Callable<Reply> call(MockMvc mvc, MockHttpServletRequestBuilder request) {
        return () -> {
            var response = mvc.perform(request).andReturn().getResponse();
            return new Reply(response.getStatus(), response.getContentAsString());
        };
    }

    static List<Reply> parallel(List<Callable<Reply>> calls) throws Exception {
        var pool = Executors.newFixedThreadPool(calls.size());
        try {
            var start = new CyclicBarrier(calls.size());
            List<Future<Reply>> running = new ArrayList<>();
            for (Callable<Reply> c : calls) {
                running.add(pool.submit(() -> {
                    start.await(TIMEOUT_SECONDS, TimeUnit.SECONDS);
                    return c.call();
                }));
            }
            List<Reply> replies = new ArrayList<>();
            for (Future<Reply> f : running) replies.add(f.get(TIMEOUT_SECONDS, TimeUnit.SECONDS));
            return replies;
        } finally {
            pool.shutdownNow();
        }
    }

    /**
     * Holds the row(s) selected FOR UPDATE by {@code lockSql} (one parameter), starts {@code first}, waits until it
     * is blocked, starts {@code second}, waits until it is blocked too, then lets go. Replies are first, second.
     */
    static List<Reply> queued(String lockSql, Object id, Callable<Reply> first, Callable<Reply> second) throws Exception {
        var pool = Executors.newFixedThreadPool(2);
        try (Connection holder = connection(); Connection observer = connection()) {
            hold(holder, lockSql, id);
            Future<Reply> a, b;
            try {
                a = pool.submit(first);
                awaitBlocked(observer, 1, a);
                b = pool.submit(second);
                awaitBlocked(observer, 2, b);
            } finally {
                holder.rollback();
            }
            return List.of(a.get(TIMEOUT_SECONDS, TimeUnit.SECONDS), b.get(TIMEOUT_SECONDS, TimeUnit.SECONDS));
        } finally {
            pool.shutdownNow();
        }
    }

    /** {@code during} runs to completion while {@code held} is in flight, blocked on the row lock. Replies are held, during. */
    static List<Reply> whileHeld(String lockSql, Object id, Callable<Reply> held, Callable<Reply> during) throws Exception {
        var pool = Executors.newFixedThreadPool(2);
        try (Connection holder = connection(); Connection observer = connection()) {
            hold(holder, lockSql, id);
            Future<Reply> a;
            Reply b;
            try {
                a = pool.submit(held);
                awaitBlocked(observer, 1, a);
                b = pool.submit(during).get(TIMEOUT_SECONDS, TimeUnit.SECONDS);
            } finally {
                holder.rollback();
            }
            return List.of(a.get(TIMEOUT_SECONDS, TimeUnit.SECONDS), b);
        } finally {
            pool.shutdownNow();
        }
    }

    private static Connection connection() throws Exception {
        return DriverManager.getConnection(IntegrationBase.dbUrl(), IntegrationBase.dbUser(), IntegrationBase.dbPassword());
    }

    private static void hold(Connection holder, String lockSql, Object id) throws Exception {
        holder.setAutoCommit(false);
        try (var statement = holder.prepareStatement(lockSql)) {
            statement.setObject(1, id);
            try (var rows = statement.executeQuery()) {
                if (!rows.next()) throw new IllegalStateException("Nothing to lock");
            }
        }
    }

    private static void awaitBlocked(Connection observer, int expected, Future<Reply> latest) throws Exception {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(TIMEOUT_SECONDS);
        try (var statement = observer.prepareStatement(
                "SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() AND cardinality(pg_blocking_pids(pid)) > 0")) {
            while (true) {
                try (var rows = statement.executeQuery()) {
                    rows.next();
                    if (rows.getInt(1) >= expected) return;
                }
                if (latest.isDone()) throw new AssertionError("The request finished without waiting for the lock: " + latest.get());
                if (System.nanoTime() > deadline) throw new AssertionError("No " + expected + " blocked statements in time");
                Thread.onSpinWait();
            }
        }
    }
}
