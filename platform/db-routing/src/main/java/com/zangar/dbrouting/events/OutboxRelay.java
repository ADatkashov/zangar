package com.zangar.dbrouting.events;

import java.sql.Connection;
import java.sql.SQLException;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

/**
 * Publishes one database's outbox. Run one or more per shard: rows are claimed with SKIP LOCKED. Delivery
 * is at least once and unordered across retries, so consumers must be idempotent.
 */
public final class OutboxRelay {
    public record Settings(int batchSize, int maxAttempts, Duration firstBackoff, Duration maxBackoff) {
        public static Settings defaults() {
            return new Settings(50, 10, Duration.ofSeconds(1), Duration.ofMinutes(10));
        }
    }

    private final DataSource dataSource;
    private final Publisher publisher;
    private final Settings settings;

    @FunctionalInterface
    public interface Publisher {
        /** Throwing means "not delivered"; the event is retried later. */
        void publish(Event event) throws Exception;
    }

    public OutboxRelay(DataSource dataSource, Publisher publisher, Settings settings) {
        this.dataSource = dataSource;
        this.publisher = publisher;
        this.settings = settings;
    }

    private record Claimed(Event event, int attempts) { }

    /**
     * Processes one batch; returns how many events were published. The claim is a plain JDBC transaction that
     * Spring does not see, so a publisher may open its own (routed) transaction on another database.
     */
    public int drain() {
        try (Connection connection = dataSource.getConnection()) {
            connection.setAutoCommit(false);
            try {
                int published = drain(new JdbcTemplate(new SingleConnectionDataSource(connection, true)));
                connection.commit();
                return published;
            } finally {
                // No effect after a commit; releases the claimed rows after any failure.
                connection.rollback();
                connection.setAutoCommit(true);
            }
        } catch (SQLException e) {
            throw new IllegalStateException("outbox relay cannot use its database", e);
        }
    }

    private int drain(JdbcTemplate jdbc) {
        List<Claimed> claimed = jdbc.query("""
                SELECT * FROM event_outbox WHERE published_at IS NULL AND dead_at IS NULL
                    AND next_attempt_at <= clock_timestamp()
                ORDER BY created_at, id LIMIT ? FOR UPDATE SKIP LOCKED""",
                (rs, i) -> new Claimed(new Event(rs.getObject("id", UUID.class), rs.getString("domain_code"),
                        rs.getObject("city_id", UUID.class), rs.getString("event_type"),
                        rs.getString("aggregate_id"), rs.getString("payload")), rs.getInt("attempts")),
                settings.batchSize());
        int published = 0;
        for (Claimed item : claimed) {
            try {
                publisher.publish(item.event());
                jdbc.update("UPDATE event_outbox SET published_at = clock_timestamp(), attempts = attempts + 1, "
                        + "last_error = NULL WHERE id = ?", item.event().id());
                published++;
            } catch (Exception e) {
                failed(jdbc, item, e);
            }
        }
        return published;
    }

    /** Returns a dead-lettered event to the queue after its cause has been fixed. */
    public boolean requeue(UUID eventId) {
        return new JdbcTemplate(dataSource).update("UPDATE event_outbox SET dead_at = NULL, attempts = 0, "
                + "next_attempt_at = clock_timestamp() WHERE id = ? AND dead_at IS NOT NULL", eventId) == 1;
    }

    Duration backoff(int attempts) {
        Duration delay = settings.firstBackoff().multipliedBy(1L << Math.min(attempts - 1, 30));
        return delay.compareTo(settings.maxBackoff()) > 0 ? settings.maxBackoff() : delay;
    }

    private void failed(JdbcTemplate jdbc, Claimed item, Exception error) {
        int attempts = item.attempts() + 1;
        // The exception class only: messages may carry payload data.
        jdbc.update("UPDATE event_outbox SET attempts = ?, last_error = ?, "
                        + "next_attempt_at = clock_timestamp() + ? * interval '1 millisecond', "
                        + "dead_at = CASE WHEN ? THEN clock_timestamp() END WHERE id = ?",
                attempts, error.getClass().getName(), backoff(attempts).toMillis(),
                attempts >= settings.maxAttempts(), item.event().id());
    }
}
