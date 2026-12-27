package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.booking.application.PolicyViews.Change;
import com.zangar.homeservices.booking.application.PolicyViews.Policy;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The single settings row of the order rules and its change journal. */
@Repository
public class OrderPolicyRepository {
    private final JdbcClient jdbc;

    OrderPolicyRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public int value(String column) {
        return jdbc.sql("SELECT " + column + " FROM control_order_policy WHERE id = 1").query(Integer.class).single();
    }

    public Policy policy(String auditAction) {
        List<Change> journal = jdbc.sql("""
                SELECT created_at, actor_subject FROM control_configuration_event WHERE action = :a
                ORDER BY created_at DESC, id DESC LIMIT 10""").param("a", auditAction)
                .query((rs, n) -> new Change(rs.getObject(1, OffsetDateTime.class).toString(), rs.getString(2))).list();
        return jdbc.sql("SELECT decision_window_minutes, min_lead_minutes, version, updated_at, updated_by FROM control_order_policy WHERE id = 1")
                .query((rs, n) -> new Policy(rs.getInt(1), rs.getInt(2), rs.getInt(3), rs.getObject(4, OffsetDateTime.class).toString(),
                        rs.getString(5), journal)).single();
    }

    public int update(String actor, int decisionWindowMinutes, int minLeadMinutes, int version) {
        return jdbc.sql("""
                UPDATE control_order_policy SET decision_window_minutes = :d, min_lead_minutes = :l, version = version + 1,
                       updated_at = clock_timestamp(), updated_by = :a
                WHERE id = 1 AND version = :v""")
                .param("d", decisionWindowMinutes).param("l", minLeadMinutes).param("a", actor).param("v", version).update();
    }
}
