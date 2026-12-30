package com.zangar.globaldata.producer;

import com.zangar.globaldata.Envelope;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import javax.sql.DataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.JsonNodeFactory;

/**
 * Records events in the same local transaction as the business change. {@code source} is the domain code the
 * platform knows this service by.
 */
public final class Outbox {
    private final String source;
    private final DataSource dataSource;
    private final JdbcTemplate jdbc;

    public record Change(String type, int schemaVersion, String aggregateType, String aggregateId, UUID cityId,
            boolean deleted, JsonNode payload) {
        public static Change of(String type, String aggregateType, String aggregateId, JsonNode payload) {
            return new Change(type, 1, aggregateType, aggregateId, null, false, payload);
        }

        public static Change tombstone(String type, String aggregateType, String aggregateId) {
            return new Change(type, 1, aggregateType, aggregateId, null, true,
                    JsonNodeFactory.instance.objectNode());
        }
    }

    public Outbox(String source, DataSource dataSource) {
        this.source = source;
        this.dataSource = dataSource;
        this.jdbc = new JdbcTemplate(dataSource);
    }

    public Envelope append(Change change) {
        requireTransaction();
        // The row lock orders changes of one aggregate by commit. The clock floor keeps versions rising after a
        // restore of this database or a move of the aggregate to another shard.
        long version = jdbc.queryForObject("""
                INSERT INTO global_aggregate_version AS v (aggregate_type, aggregate_id, version)
                VALUES (?, ?, (extract(epoch FROM clock_timestamp()) * 1000)::bigint)
                ON CONFLICT (aggregate_type, aggregate_id)
                DO UPDATE SET version = greatest(v.version + 1, excluded.version) RETURNING version""",
                Long.class, change.aggregateType(), change.aggregateId());
        return insert(change, version);
    }

    /**
     * Records an event that nothing is ever ordered against ({@code FACT}: audit, commands), each usually an aggregate
     * of its own, so no version is kept for it: the clock serves. The platform handler must be commutative.
     */
    public Envelope appendFact(Change change) {
        requireTransaction();
        return insert(change, System.currentTimeMillis());
    }

    private Envelope insert(Change change, long version) {
        Envelope event = new Envelope(UUID.randomUUID(), source, change.type(), change.schemaVersion(),
                change.aggregateType(), change.aggregateId(), version, Instant.now(), change.cityId(),
                change.deleted(), change.payload());
        jdbc.update("""
                INSERT INTO global_outbox (event_id, source, event_type, schema_version, aggregate_type,
                    aggregate_id, version, city_id, deleted, occurred_at, payload)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?::jsonb)""",
                event.eventId(), source, event.type(), event.schemaVersion(), event.aggregateType(),
                event.aggregateId(), version, event.cityId(), event.deleted(), Timestamp.from(event.occurredAt()),
                event.payload().toString());
        return event;
    }

    /** Drops undelivered events of an erased aggregate; send its tombstone afterwards. */
    public int erase(String aggregateType, String aggregateId) {
        requireTransaction();
        return jdbc.update("DELETE FROM global_outbox WHERE aggregate_type = ? AND aggregate_id = ? "
                + "AND delivered_at IS NULL", aggregateType, aggregateId);
    }

    /**
     * Replaces one payload value of the dead letters that hold it, for an erasure: they are kept for a requeue, so they
     * must not keep an erased subject. {@code field} is a payload property chosen by the caller's code.
     */
    public int redactDeadLetters(String field, String value, String replacement) {
        return jdbc.update("UPDATE global_outbox SET payload = jsonb_set(payload, ARRAY[?], to_jsonb(?::text)) "
                + "WHERE dead_at IS NOT NULL AND payload->>? = ?", field, replacement, field, value);
    }

    /** Returns a dead letter to the queue after its cause has been fixed. */
    public boolean requeue(UUID eventId) {
        return jdbc.update("UPDATE global_outbox SET dead_at = NULL, attempts = 0, failures = 0, "
                + "next_attempt_at = clock_timestamp() WHERE event_id = ? AND dead_at IS NOT NULL", eventId) == 1;
    }

    public int purgeDelivered(Duration olderThan) {
        return jdbc.update("DELETE FROM global_outbox WHERE delivered_at < clock_timestamp() "
                + "- ? * interval '1 second'", olderThan.toSeconds());
    }

    private void requireTransaction() {
        if (!TransactionSynchronizationManager.isActualTransactionActive()
                || TransactionSynchronizationManager.getResource(dataSource) == null) {
            throw new IllegalStateException("an outbox event must be written inside the business transaction");
        }
    }
}
