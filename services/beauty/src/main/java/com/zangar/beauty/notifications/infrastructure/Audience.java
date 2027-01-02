package com.zangar.beauty.notifications.infrastructure;

import java.util.UUID;

/** Which appointment events a role may see; the predicate is shared by the feed and the read marker. */
public record Audience(String scopeSql, Object scopeValue, String actorSql, boolean includeDetail) {
    public static Audience consumer(String subject) {
        return new Audience("a.consumer_subject = :v", subject, // A specialist's decline only hands the visit back to the salon; the client's booking stands.
                "e.actor_role <> 'consumer' AND NOT (e.actor_role = 'pro' AND e.action = 'decline')", true);
    }

    public static Audience partner(UUID partnerId) {
        return new Audience("a.partner_id = :v", partnerId, "e.actor_role <> 'business'", false);
    }

    public static Audience pro(UUID specialistId) {
        return new Audience(
                "a.specialist_id = :v",
                specialistId,
                "e.actor_role <> 'pro' AND (e.action IN ('decline','assign','cancel','start','complete','no_show','reschedule') OR (e.action = 'confirm' AND e.to_status = 'assigned'))",
                false);
    }
}
