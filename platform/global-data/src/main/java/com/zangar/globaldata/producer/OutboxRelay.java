package com.zangar.globaldata.producer;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import io.micrometer.core.instrument.Gauge;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Tags;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Sends one database's outbox. Delivery is at least once and not ordered across retries. Rows are leased, so no
 * database transaction stays open during the call and a relay that dies releases them when the lease ends.
 * A transport outage is retried for ever; only an event the platform rejects can become a dead letter.
 */
public final class OutboxRelay {
    public record Settings(int batchSize, int maxAttempts, Duration firstBackoff, Duration maxBackoff,
            Duration lease) {
        public static Settings defaults() {
            return new Settings(50, 10, Duration.ofSeconds(1), Duration.ofMinutes(10), Duration.ofMinutes(1));
        }
    }

    private static final Logger log = LoggerFactory.getLogger(OutboxRelay.class);
    private final JdbcTemplate jdbc;
    private final Delivery.Transport transport;
    private final Settings settings;
    private final MeterRegistry meters;

    private record Claimed(long seq, Envelope event, int attempts, int failures) { }

    public OutboxRelay(DataSource dataSource, Delivery.Transport transport, Settings settings,
            MeterRegistry meters) {
        this(dataSource, transport, settings, meters, Tags.empty());
    }

    /** {@code tags} tell apart the gauges of several outboxes of one service, one per shard. */
    public OutboxRelay(DataSource dataSource, Delivery.Transport transport, Settings settings, MeterRegistry meters,
            Tags tags) {
        this.jdbc = new JdbcTemplate(dataSource);
        this.transport = transport;
        this.settings = settings;
        this.meters = meters;
        gauge("zangar.global.outbox.pending",
                "SELECT count(*) FROM global_outbox WHERE delivered_at IS NULL AND dead_at IS NULL", tags);
        gauge("zangar.global.outbox.dead", "SELECT count(*) FROM global_outbox WHERE dead_at IS NOT NULL", tags);
        gauge("zangar.global.outbox.oldest.seconds", "SELECT coalesce(extract(epoch FROM clock_timestamp() "
                + "- min(occurred_at)), 0) FROM global_outbox WHERE delivered_at IS NULL AND dead_at IS NULL", tags);
    }

    private void gauge(String name, String sql, Tags tags) {
        Gauge.builder(name, () -> jdbc.queryForObject(sql, Double.class)).tags(tags).register(meters);
    }

    /** Sends one batch; returns how many events the platform now holds. */
    public int drain() {
        List<Claimed> claimed = claim();
        if (claimed.isEmpty()) {
            return 0;
        }
        Map<UUID, Delivery.Result> results;
        try {
            results = transport.send(claimed.stream().map(Claimed::event).toList()).stream()
                    .collect(Collectors.toMap(Delivery.Result::eventId, r -> r, (first, second) -> first));
        } catch (Exception e) {
            if (e instanceof InterruptedException) {
                Thread.currentThread().interrupt();
            }
            // The class only: a message may carry payload data.
            log.warn("global outbox transport failed: {}", e.getClass().getSimpleName());
            claimed.forEach(item -> unreachable(item, e.getClass().getSimpleName()));
            meters.counter("zangar.global.relay", "result", "unreachable").increment(claimed.size());
            return 0;
        }
        int delivered = 0;
        for (Claimed item : claimed) {
            Delivery.Result result = results.get(item.event().eventId());
            if (result == null) {
                unreachable(item, "no_verdict");
            } else if (result.status() == Delivery.Status.REJECTED) {
                rejected(item, result);
            } else {
                jdbc.update("UPDATE global_outbox SET delivered_at = clock_timestamp(), payload = '{}'::jsonb, "
                        + "last_error = NULL WHERE seq = ?", item.seq());
                delivered++;
            }
            meters.counter("zangar.global.relay", "result",
                    result == null ? "no_verdict" : result.status().name().toLowerCase(java.util.Locale.ROOT))
                    .increment();
        }
        return delivered;
    }

    private List<Claimed> claim() {
        List<Claimed> claimed = new ArrayList<>(jdbc.query("""
                WITH due AS MATERIALIZED (SELECT seq FROM global_outbox WHERE delivered_at IS NULL
                    AND dead_at IS NULL AND next_attempt_at <= clock_timestamp()
                    ORDER BY seq LIMIT ? FOR UPDATE SKIP LOCKED)
                UPDATE global_outbox o SET next_attempt_at = clock_timestamp() + ? * interval '1 millisecond'
                FROM due WHERE o.seq = due.seq RETURNING o.*""",
                (rs, i) -> new Claimed(rs.getLong("seq"), new Envelope(rs.getObject("event_id", UUID.class),
                        rs.getString("source"), rs.getString("event_type"), rs.getInt("schema_version"),
                        rs.getString("aggregate_type"), rs.getString("aggregate_id"), rs.getLong("version"),
                        rs.getTimestamp("occurred_at").toInstant(), rs.getObject("city_id", UUID.class),
                        rs.getBoolean("deleted"), Json.parse(rs.getString("payload"))),
                        rs.getInt("attempts"), rs.getInt("failures")),
                Math.min(settings.batchSize(), Delivery.MAX_BATCH), settings.lease().toMillis()));
        claimed.sort(Comparator.comparingLong(Claimed::seq));
        return claimed;
    }

    private void unreachable(Claimed item, String error) {
        int failures = item.failures() + 1;
        jdbc.update("UPDATE global_outbox SET failures = ?, last_error = ?, "
                        + "next_attempt_at = clock_timestamp() + ? * interval '1 millisecond' WHERE seq = ?",
                failures, error, backoff(failures).toMillis(), item.seq());
    }

    private void rejected(Claimed item, Delivery.Result result) {
        int attempts = item.attempts() + 1;
        boolean dead = !result.retryable() || attempts >= settings.maxAttempts();
        jdbc.update("UPDATE global_outbox SET attempts = ?, last_error = ?, "
                        + "next_attempt_at = clock_timestamp() + ? * interval '1 millisecond', "
                        + "dead_at = CASE WHEN ? THEN clock_timestamp() END WHERE seq = ?",
                attempts, result.code(), backoff(attempts).toMillis(), dead, item.seq());
        if (dead) {
            log.warn("global outbox dead letter {} code {}", item.event(), result.code());
        }
    }

    Duration backoff(int attempts) {
        Duration delay = settings.firstBackoff().multipliedBy(1L << Math.min(attempts - 1, 30));
        return delay.compareTo(settings.maxBackoff()) > 0 ? settings.maxBackoff() : delay;
    }
}
