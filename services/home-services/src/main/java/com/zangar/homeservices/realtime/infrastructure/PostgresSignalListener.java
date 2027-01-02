package com.zangar.homeservices.realtime.infrastructure;

import com.zangar.dbrouting.domain.DomainRouting;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.function.BooleanSupplier;
import org.postgresql.PGConnection;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.DisposableBean;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

/**
 * Wakes this instance after any instance commits a change (LISTEN/NOTIFY). It holds its own connection, outside the
 * pool, only while somebody is connected, so an idle service lets the database sleep. When the connection cannot be had
 * or breaks, the wake-up still fires on the poll interval: delivery gets slower, nothing is lost.
 */
@Component
public class PostgresSignalListener implements DisposableBean {
    private static final Logger log = LoggerFactory.getLogger(PostgresSignalListener.class);
    private static final Duration IDLE_CHECK = Duration.ofSeconds(1);

    private final Connector connector;
    private final DomainRouting routed;
    /** Listeners of the shards other than the primary (or only) one, by shard code. */
    private final Map<String, Thread> others = new HashMap<>();
    private BooleanSupplier wanted;
    private Runnable wake;
    private final Duration pollInterval;
    private volatile boolean running;
    private volatile boolean listening;
    private volatile long reconnects;
    private Thread thread;

    PostgresSignalListener(Environment environment, ObjectProvider<DomainRouting> routing,
                           @Value("${zangar.realtime.poll-interval:PT10S}") Duration pollInterval) {
        DomainRouting routed = routing.getIfAvailable();
        this.routed = routed;
        this.connector = routed == null ? direct(environment) : () -> routed.dedicatedConnection(null);
        this.pollInterval = pollInterval;
    }

    @FunctionalInterface
    private interface Connector {
        Connection connect() throws SQLException;
    }

    private static Connector direct(Environment environment) {
        String url = environment.getRequiredProperty("spring.datasource.url");
        String user = environment.getRequiredProperty("spring.datasource.username");
        String password = environment.getRequiredProperty("spring.datasource.password");
        return () -> DriverManager.getConnection(url, user, password);
    }

    public synchronized void start(BooleanSupplier wanted, Runnable wake) {
        if (running) return;
        running = true;
        this.wanted = wanted;
        this.wake = wake;
        thread = Thread.ofPlatform().daemon().name("realtime-listener").start(() -> run(connector, wanted, wake));
    }

    /** One more listener, for another shard of the domain; repeating it does nothing. */
    public synchronized void alsoListen(String shard) {
        if (running) {
            others.computeIfAbsent(shard, code -> Thread.ofPlatform().daemon().name("realtime-listener-" + code)
                    .start(() -> run(() -> routed.dedicatedConnection(code), wanted, wake)));
        }
    }

    public boolean listening() { return listening; }

    public long reconnects() { return reconnects; }

    private void run(Connector source, BooleanSupplier wanted, Runnable wake) {
        while (running) {
            try {
                if (!wanted.getAsBoolean()) {
                    Thread.sleep(IDLE_CHECK);
                    continue;
                }
                listen(source, wanted, wake);
            } catch (InterruptedException e) {
                return;
            } catch (SQLException | RuntimeException e) {
                if (!running) return;
                reconnects++;
                log.warn("realtime listener unavailable, polling instead: {}", e.getClass().getSimpleName());
                try {
                    Thread.sleep(pollInterval);
                } catch (InterruptedException interrupted) {
                    return;
                }
                wake.run();
            } finally {
                listening = false;
            }
        }
    }

    private void listen(Connector source, BooleanSupplier wanted, Runnable wake) throws SQLException {
        try (Connection connection = source.connect();
             Statement statement = connection.createStatement()) {
            statement.execute("LISTEN zangar_realtime");
            listening = true;
            log.info("realtime listener connected");
            // Anything committed while there was no listener.
            wake.run();
            long lastWake = System.nanoTime();
            PGConnection pg = connection.unwrap(PGConnection.class);
            while (running && wanted.getAsBoolean()) {
                var notifications = pg.getNotifications((int) IDLE_CHECK.toMillis());
                boolean due = System.nanoTime() - lastWake >= pollInterval.toNanos();
                if ((notifications != null && notifications.length > 0) || due) {
                    wake.run();
                    lastWake = System.nanoTime();
                }
                // A silently dead connection (suspended database, dropped NAT entry) must not look healthy.
                if (due && !connection.isValid(5)) throw new SQLException("listener connection lost");
            }
        }
    }

    @Override
    public synchronized void destroy() {
        running = false;
        if (thread != null) thread.interrupt();
        others.values().forEach(Thread::interrupt);
    }
}
