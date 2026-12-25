package com.zangar.homeservices.booking.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Operator-configurable order rules (slot 110). Both values are enforced by the booking paths: the decision window sets the
 * deadline of new requests (existing deadlines are not moved), the minimum lead time hides and rejects near slots for
 * customers. Partner and operator reschedules are not limited by the lead time.
 */
@Service
public class OrderPolicyService {
    public record Change(String at, String actor) {}

    public record Policy(int decisionWindowMinutes, int minLeadMinutes, int version, String updatedAt, String updatedBy, List<Change> journal) {}

    public static final String ACTION = "settings.orders.update";

    private final JdbcClient jdbc;

    OrderPolicyService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    Duration decisionWindow() {
        return Duration.ofMinutes(value("decision_window_minutes"));
    }

    Duration minLead() {
        return Duration.ofMinutes(value("min_lead_minutes"));
    }

    private int value(String column) {
        return jdbc.sql("SELECT " + column + " FROM control_order_policy WHERE id = 1").query(Integer.class).single();
    }

    @Transactional(readOnly = true)
    public Policy policy() {
        List<Change> journal = jdbc.sql("""
                SELECT created_at, actor_subject FROM control_configuration_event WHERE action = :a
                ORDER BY created_at DESC, id DESC LIMIT 10""").param("a", ACTION)
                .query((rs, n) -> new Change(rs.getObject(1, OffsetDateTime.class).toString(), rs.getString(2))).list();
        return jdbc.sql("SELECT decision_window_minutes, min_lead_minutes, version, updated_at, updated_by FROM control_order_policy WHERE id = 1")
                .query((rs, n) -> new Policy(rs.getInt(1), rs.getInt(2), rs.getInt(3), rs.getObject(4, OffsetDateTime.class).toString(),
                        rs.getString(5), journal)).single();
    }

    /** Optimistic: {@code version} is the one the operator read; a stale write is refused. */
    @Transactional
    public void update(String actor, int decisionWindowMinutes, int minLeadMinutes, int version) {
        int changed = jdbc.sql("""
                UPDATE control_order_policy SET decision_window_minutes = :d, min_lead_minutes = :l, version = version + 1,
                       updated_at = clock_timestamp(), updated_by = :a
                WHERE id = 1 AND version = :v""")
                .param("d", decisionWindowMinutes).param("l", minLeadMinutes).param("a", actor).param("v", version).update();
        if (changed == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "stale_version", "The settings were changed by someone else");
        }
    }
}
