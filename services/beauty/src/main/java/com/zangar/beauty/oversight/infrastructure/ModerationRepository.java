package com.zangar.beauty.oversight.infrastructure;

import com.zangar.beauty.oversight.domain.ModerationTarget;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Suspension flags. The table and column names come from the enum, never from input. */
@Repository
public class ModerationRepository {
    private final JdbcClient jdbc;

    ModerationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The salon that owns the target; empty when the target does not exist. */
    public Optional<UUID> salonOf(ModerationTarget target, UUID id) {
        String sql = switch (target) {
            case PARTNER -> "SELECT id FROM partner WHERE id = :id";
            case SPECIALIST -> "SELECT partner_id FROM specialist WHERE id = :id";
            case SERVICE -> "SELECT partner_id FROM service_offer WHERE id = :id";
        };
        return jdbc.sql(sql).param("id", id).query(UUID.class).optional();
    }

    /** False when the target already is in the requested state. */
    public boolean setSuspended(ModerationTarget target, UUID id, boolean suspended, String reason) {
        String sql = switch (target) {
            case PARTNER -> "UPDATE partner SET suspended_at = CASE WHEN :on THEN current_timestamp END, "
                    + "suspension_reason = :reason, updated_at = current_timestamp "
                    + "WHERE id = :id AND (suspended_at IS NOT NULL) <> :on";
            case SERVICE -> "UPDATE service_offer SET suspended_at = CASE WHEN :on THEN current_timestamp END, "
                    + "suspension_reason = :reason, updated_at = current_timestamp "
                    + "WHERE id = :id AND (suspended_at IS NOT NULL) <> :on";
            case SPECIALIST -> "UPDATE specialist SET restricted = :on, "
                    + "restricted_at = CASE WHEN :on THEN current_timestamp END, restriction_reason = :reason, "
                    + "updated_at = current_timestamp WHERE id = :id AND restricted <> :on";
        };
        return jdbc.sql(sql).param("id", id).param("on", suspended).param("reason", reason).update() == 1;
    }
}
