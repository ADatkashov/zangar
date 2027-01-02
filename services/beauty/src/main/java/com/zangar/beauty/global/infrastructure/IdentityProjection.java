package com.zangar.beauty.global.infrastructure;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.consumer.ProjectionHandler;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

/**
 * The {@code identity-beauty} stream. Profiles, roles and addresses are not kept: this service acts only on push
 * switched off, a superseded installation, a pending deletion and an erasure. The work of a deletion is done by a job
 * from the rows written here, never inside the pull.
 */
public class IdentityProjection implements ProjectionHandler {
    public static final String STREAM = "identity-beauty";

    @Override
    public String stream() {
        return STREAM;
    }

    @Override
    public void upsert(Envelope state, JdbcTemplate jdbc) {
        switch (state.aggregateType()) {
            case "account" -> account(state.aggregateId(), state.payload(), jdbc);
            case "device" -> device(state.payload(), jdbc);
            case "erasure" -> jdbc.update("INSERT INTO global_erasure (subject, state) VALUES (?, 'PENDING') "
                    + "ON CONFLICT DO NOTHING", state.aggregateId());
            default -> {
                // Addresses of Beauty are none; a later aggregate of the stream is not needed here.
            }
        }
    }

    /** A tombstone: for an account it means that the person has been erased. */
    @Override
    public void remove(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        switch (aggregateType) {
            case "account" -> {
                jdbc.update("DELETE FROM global_push_restriction WHERE subject = ?", aggregateId);
                jdbc.update("INSERT INTO global_erasure (subject, state) VALUES (?, 'ERASED') ON CONFLICT (subject) "
                        + "DO UPDATE SET state = 'ERASED', updated_at = current_timestamp", aggregateId);
            }
            case "device" -> suppress(aggregateId, jdbc);
            case "erasure" -> jdbc.update("DELETE FROM global_erasure WHERE subject = ? AND state = 'PENDING'",
                    aggregateId);
            default -> {
                // Nothing kept.
            }
        }
    }

    /**
     * Gone from the platform without a tombstone, as after a restore of its database. Absence is not an erasure, and a
     * restriction is not lifted by it.
     */
    @Override
    public void orphan(String aggregateType, String aggregateId, JdbcTemplate jdbc) {
        if ("erasure".equals(aggregateType)) {
            remove(aggregateType, aggregateId, jdbc);
        }
    }

    private static void account(String subject, JsonNode state, JdbcTemplate jdbc) {
        jdbc.update("DELETE FROM global_push_restriction WHERE subject = ?", subject);
        for (var app : state.path("notifications").properties()) {
            if (!app.getValue().path("push").asBoolean(true)) {
                jdbc.update("INSERT INTO global_push_restriction (subject, app) VALUES (?, ?)", subject, app.getKey());
            }
        }
    }

    /** The winning registration of an installation: ours is silenced when it belongs to another person. */
    private static void device(JsonNode winner, JdbcTemplate jdbc) {
        String app = winner.required("app").asString();
        UUID installation = UUID.fromString(winner.required("installationId").asString());
        jdbc.update("DELETE FROM global_device_suppression WHERE app = ? AND installation_id = ?", app, installation);
        jdbc.update("INSERT INTO global_device_suppression (app, installation_id) SELECT app, installation_id "
                + "FROM notification_device WHERE app = ? AND installation_id = ? AND subject <> ?", app, installation,
                winner.required("subject").asString());
    }

    private static void suppress(String key, JdbcTemplate jdbc) {
        int colon = key.indexOf(':');
        jdbc.update("INSERT INTO global_device_suppression (app, installation_id) VALUES (?, ?) ON CONFLICT DO NOTHING",
                key.substring(0, colon), UUID.fromString(key.substring(colon + 1)));
    }
}
