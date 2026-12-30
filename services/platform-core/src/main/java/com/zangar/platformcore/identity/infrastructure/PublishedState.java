package com.zangar.platformcore.identity.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.StateStreams;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * The {@code identity} stream. A state equal to the published one is not published again, so a re-synchronisation
 * changes nothing downstream.
 */
public class PublishedState {
    public static final String STREAM = "identity";
    private final JdbcTemplate jdbc;
    private final StateStreams streams;

    public PublishedState(JdbcTemplate jdbc, StateStreams streams) {
        this.jdbc = jdbc;
        this.streams = streams;
    }

    private record Current(boolean deleted, JsonNode payload) { }

    public void publish(String aggregate, String id, JsonNode payload) {
        Current current = current(aggregate, id);
        if (current == null || current.deleted() || !current.payload().equals(Json.parse(payload.toString()))) {
            streams.publish(StateStreams.State.of(STREAM, type(aggregate), aggregate, id, payload));
        }
    }

    /** Removes an aggregate that may have been published. */
    public void remove(String aggregate, String id) {
        Current current = current(aggregate, id);
        if (current != null && !current.deleted()) {
            streams.erase(STREAM, type(aggregate), aggregate, id);
        }
    }

    /** The account tombstone is sent even if nothing was published: it tells every domain to erase the person. */
    public void eraseAccount(String subject) {
        Current current = current("account", subject);
        if (current == null || !current.deleted()) {
            streams.erase(STREAM, type("account"), "account", subject);
        }
    }

    private static String type(String aggregate) {
        return "identity." + aggregate + ".state";
    }

    private Current current(String aggregate, String id) {
        List<Current> rows = jdbc.query("SELECT deleted, payload::text FROM global_state WHERE stream = ? "
                        + "AND aggregate_type = ? AND aggregate_id = ?",
                (rs, i) -> new Current(rs.getBoolean(1), Json.parse(rs.getString(2))), STREAM, aggregate, id);
        return rows.isEmpty() ? null : rows.getFirst();
    }
}
