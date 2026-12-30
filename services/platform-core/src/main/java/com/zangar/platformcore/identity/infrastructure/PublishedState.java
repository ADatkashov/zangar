package com.zangar.platformcore.identity.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.StateStreams;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * The identity streams, one per reading domain, so that each receives only what it needs. A state equal to the
 * published one is not published again, so a re-synchronisation changes nothing downstream.
 */
public class PublishedState {
    private final JdbcTemplate jdbc;
    private final StateStreams streams;

    public PublishedState(JdbcTemplate jdbc, StateStreams streams) {
        this.jdbc = jdbc;
        this.streams = streams;
    }

    public static String stream(String domain) {
        return "identity-" + domain;
    }

    private record Current(boolean deleted, JsonNode payload) { }

    public void publish(String domain, String aggregate, String id, JsonNode payload) {
        Current current = current(domain, aggregate, id);
        if (current == null || current.deleted() || !current.payload().equals(Json.parse(payload.toString()))) {
            streams.publish(StateStreams.State.of(stream(domain), type(aggregate), aggregate, id, payload));
        }
    }

    public boolean published(String domain, String aggregate, String id) {
        Current current = current(domain, aggregate, id);
        return current != null && !current.deleted();
    }

    /** Removes an aggregate that may have been published. */
    public void remove(String domain, String aggregate, String id) {
        if (published(domain, aggregate, id)) {
            streams.erase(stream(domain), type(aggregate), aggregate, id);
        }
    }

    /** The account tombstone is sent even if nothing was published: it tells the domain to erase the person. */
    public void eraseAccount(String domain, String subject) {
        Current current = current(domain, "account", subject);
        if (current == null || !current.deleted()) {
            streams.erase(stream(domain), type("account"), "account", subject);
        }
    }

    private static String type(String aggregate) {
        return "identity." + aggregate + ".state";
    }

    private Current current(String domain, String aggregate, String id) {
        List<Current> rows = jdbc.query("SELECT deleted, payload::text FROM global_state WHERE stream = ? "
                        + "AND aggregate_type = ? AND aggregate_id = ?",
                (rs, i) -> new Current(rs.getBoolean(1), Json.parse(rs.getString(2))), stream(domain), aggregate, id);
        return rows.isEmpty() ? null : rows.getFirst();
    }
}
