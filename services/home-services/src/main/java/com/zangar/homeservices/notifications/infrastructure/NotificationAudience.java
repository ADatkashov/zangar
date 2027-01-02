package com.zangar.homeservices.notifications.infrastructure;

import java.util.UUID;

/** Which bookings and which actors count for a role. The scope column is bound server-side from the token, never from the request. */
public record NotificationAudience(String app, String scopeSql, Object scopeValue, String actorSql) {
    public static NotificationAudience consumer(String subject) {
        return new NotificationAudience("client", "b.consumer_subject = :v", subject, "e.actor_role <> 'consumer'");
    }

    public static NotificationAudience partner(UUID p) {
        return new NotificationAudience("business", "b.partner_id = :v", p, "e.actor_role <> 'business' AND e.action NOT IN ('photo_requested','photo_uploaded')");
    }

    /** ADR 015: STAFF reads only the bookings of the linked specialist; a null specialist matches nothing. */
    public static NotificationAudience partnerAssigned(UUID specialist) {
        return new NotificationAudience("business", "b.specialist_id = :v", specialist == null ? new UUID(0, 0) : specialist,
                partner(null).actorSql());
    }

    public static NotificationAudience pro(UUID sp) {
        return new NotificationAudience("pro", "b.specialist_id = :v", sp, "e.actor_role <> 'pro' AND e.action IN ('assign','reschedule','cancel','estimate_approved','estimate_rejected',"
                + "'completion_confirmed','review','dispute_opened','dispute_resolved','dispute_rejected')");
    }

    public static NotificationAudience control() {
        return new NotificationAudience("control", "e.actor_role <> :v", "control", "e.action IN ('dispute_opened','problem_reported')");
    }
}
