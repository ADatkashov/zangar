package com.zangar.homeservices.globalsync.infrastructure;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.consumer.ProjectionHandler;
import java.util.Map;
import java.util.Set;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * What this service consumes of {@code identity-home}: the restrictions of a person and the deletions it has to act on.
 * Profiles, addresses and devices stay in this service's own tables and are not copied.
 */
public final class IdentityProjection implements ProjectionHandler {
    private final boolean primary;
    /** Accounts the stream removed with a tombstone. An account merely absent after a resync is not erased. */
    private final Set<String> tombstoned;

    public IdentityProjection(boolean primary, Set<String> tombstoned) {
        this.primary = primary;
        this.tombstoned = tombstoned;
    }

    @Override
    public String stream() {
        return "identity-home";
    }

    @Override
    public void upsert(Envelope state, JdbcTemplate jdbc) {
        String id = state.aggregateId();
        switch (state.aggregateType()) {
            case "account" -> restrictions(id, state.payload(), jdbc);
            case "erasure" -> {
                // A deletion is carried out on the primary shard only.
                if (primary) {
                    jdbc.update("""
                            INSERT INTO global_erasure (subject, platform_pending) VALUES (?, true)
                            ON CONFLICT (subject) DO UPDATE SET platform_pending = true, answer = NULL""", id);
                }
            }
            default -> { }
        }
    }

    @Override
    public void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        if ("account".equals(aggregateType) && tombstoned.contains(aggregateId)) {
            jdbc.update("DELETE FROM global_restriction WHERE subject = ?", aggregateId);
            if (primary) {
                jdbc.update("""
                        INSERT INTO global_erasure (subject, platform_erased) VALUES (?, true)
                        ON CONFLICT (subject) DO UPDATE SET platform_erased = true""", aggregateId);
            }
        } else if ("erasure".equals(aggregateType) && primary) {
            jdbc.update("UPDATE global_erasure SET platform_pending = false, answer = NULL WHERE subject = ?",
                    aggregateId);
            jdbc.update("""
                    DELETE FROM global_erasure WHERE subject = ? AND NOT platform_pending AND NOT platform_erased
                      AND NOT purged_here""", aggregateId);
        }
    }

    private static void restrictions(String subject, JsonNode payload, JdbcTemplate jdbc) {
        jdbc.update("DELETE FROM global_restriction WHERE subject = ?", subject);
        for (Map.Entry<String, JsonNode> scope : payload.path("marketing").properties()) {
            for (Map.Entry<String, JsonNode> entry : scope.getValue().properties()) {
                if ("delivery".equals(entry.getKey())) {
                    delivery(subject, scope.getKey(), entry.getValue(), jdbc);
                } else if (refused(entry.getValue())) {
                    add(jdbc, subject, "marketing", scope.getKey(), entry.getKey(), null);
                }
            }
        }
        for (Map.Entry<String, JsonNode> scope : payload.path("notifications").properties()) {
            for (Map.Entry<String, JsonNode> entry : scope.getValue().properties()) {
                if (refused(entry.getValue())) {
                    add(jdbc, subject, "notification", scope.getKey(), entry.getKey(), null);
                }
            }
        }
    }

    /** The weekly limit and the quiet window; equal start and end means no window. */
    private static void delivery(String subject, String scope, JsonNode pref, JdbcTemplate jdbc) {
        int cap = pref.path("maxPerWeek").asInt(7);
        if (cap >= 0 && cap < 7) {
            add(jdbc, subject, "limit", scope, "maxPerWeek", cap);
        }
        int start = pref.path("quietStartMinute").asInt(-1);
        int end = pref.path("quietEndMinute").asInt(-1);
        if (start >= 0 && start < 1440 && end >= 0 && end < 1440 && start != end) {
            add(jdbc, subject, "quiet", scope, "quietStartMinute", start);
            add(jdbc, subject, "quiet", scope, "quietEndMinute", end);
        }
    }

    private static boolean refused(JsonNode value) {
        return value.isBoolean() && !value.asBoolean();
    }

    private static void add(JdbcTemplate jdbc, String subject, String kind, String scope, String name, Integer value) {
        jdbc.update("INSERT INTO global_restriction (subject, kind, scope, name, value) VALUES (?, ?, ?, ?, ?) "
                + "ON CONFLICT DO NOTHING", subject, kind, scope, name, value);
    }
}
