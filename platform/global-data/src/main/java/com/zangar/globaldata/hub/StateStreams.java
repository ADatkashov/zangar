package com.zangar.globaldata.hub;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.JsonNodeFactory;

/**
 * The published state of global aggregates. Every module publishes here, inside the transaction of its own change;
 * the change feed, the snapshot and erasure follow without further code.
 */
public final class StateStreams {
    public static final String SOURCE = "platform";
    private final JdbcTemplate jdbc;

    public record State(String stream, String type, int schemaVersion, String aggregateType, String aggregateId,
            UUID cityId, JsonNode payload) {
        public static State of(String stream, String type, String aggregateType, String aggregateId,
                JsonNode payload) {
            return new State(stream, type, 1, aggregateType, aggregateId, null, payload);
        }
    }

    public StateStreams(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Envelope publish(State state) {
        return write(state, false);
    }

    /** Publishes an erasure: the payload is removed here and consumers remove their copy. */
    public Envelope erase(String stream, String type, String aggregateType, String aggregateId) {
        return write(new State(stream, type, 1, aggregateType, aggregateId, null,
                JsonNodeFactory.instance.objectNode()), true);
    }

    private Envelope write(State state, boolean deleted) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()) {
            throw new IllegalStateException("state must be published inside the transaction that changed it");
        }
        jdbc.update("INSERT INTO global_stream (stream) VALUES (?) ON CONFLICT DO NOTHING", state.stream());
        // The stream row stays locked until commit, so positions become visible in order and no reader skips one.
        // A transaction publishing to several streams must take them in name order.
        long position = jdbc.queryForObject("UPDATE global_stream SET head = head + 1 WHERE stream = ? "
                + "RETURNING head", Long.class, state.stream());
        UUID eventId = UUID.randomUUID();
        Instant now = Instant.now();
        long version = jdbc.queryForObject("""
                INSERT INTO global_state AS s (stream, aggregate_type, aggregate_id, position, version, event_id,
                    event_type, schema_version, city_id, deleted, occurred_at, payload)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?::jsonb)
                ON CONFLICT (stream, aggregate_type, aggregate_id) DO UPDATE SET position = excluded.position,
                    version = greatest(s.version + 1, excluded.version), event_id = excluded.event_id,
                    event_type = excluded.event_type, schema_version = excluded.schema_version,
                    city_id = excluded.city_id, deleted = excluded.deleted, occurred_at = excluded.occurred_at,
                    payload = excluded.payload
                RETURNING version""", Long.class, state.stream(), state.aggregateType(), state.aggregateId(),
                position, now.toEpochMilli(), eventId, state.type(), state.schemaVersion(), state.cityId(), deleted,
                Timestamp.from(now), state.payload().toString());
        // Validates the contract; an invalid state rolls the whole change back.
        return new Envelope(eventId, SOURCE, state.type(), state.schemaVersion(), state.aggregateType(),
                state.aggregateId(), version, now, state.cityId(), deleted, state.payload());
    }

    public ChangeFeed.Page read(String stream, long after, int limit) {
        Head head = head(stream).orElseGet(() -> {
            // Only for a stream nobody has published to: an insert would otherwise wait for an open publisher.
            jdbc.update("INSERT INTO global_stream (stream) VALUES (?) ON CONFLICT DO NOTHING", stream);
            return head(stream).orElseThrow();
        });
        List<ChangeFeed.Change> changes = jdbc.query(
                "SELECT * FROM global_state WHERE stream = ? AND position > ? ORDER BY position LIMIT ?",
                (rs, i) -> new ChangeFeed.Change(rs.getLong("position"), new Envelope(
                        rs.getObject("event_id", UUID.class), SOURCE, rs.getString("event_type"),
                        rs.getInt("schema_version"), rs.getString("aggregate_type"), rs.getString("aggregate_id"),
                        rs.getLong("version"), rs.getTimestamp("occurred_at").toInstant(),
                        rs.getObject("city_id", UUID.class), rs.getBoolean("deleted"),
                        Json.parse(rs.getString("payload")))),
                stream, Math.max(after, 0), Math.clamp(limit, 1, ChangeFeed.MAX_PAGE));
        return new ChangeFeed.Page(head.epoch(), head.head(), changes);
    }

    private record Head(UUID epoch, long head) { }

    private Optional<Head> head(String stream) {
        return jdbc.query("SELECT epoch, head FROM global_stream WHERE stream = ?",
                (rs, i) -> new Head(rs.getObject("epoch", UUID.class), rs.getLong("head")), stream)
                .stream().findFirst();
    }

    /** Operator step after platform_db was restored: every consumer resynchronises from a snapshot. */
    public void rotateEpochs() {
        jdbc.update("UPDATE global_stream SET epoch = gen_random_uuid()");
    }
}
