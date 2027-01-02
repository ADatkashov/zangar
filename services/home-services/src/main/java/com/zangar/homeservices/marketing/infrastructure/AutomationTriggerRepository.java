package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.domain.AutomationTrigger;
import com.zangar.homeservices.marketing.domain.SegmentRule;
import com.zangar.homeservices.shared.GlobalSwitches;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Who a trigger applies to, read from existing data. Every trigger yields (ref, occ, anchor): the subject, the occurrence it is
 * handled once for, and the moment the delay counts from. Conditions join a per-subject relation {@code u}.
 */
@Repository
public class AutomationTriggerRepository {
    /** One evaluation: the trigger, its compiled conditions, the inactivity period and the age window of new occurrences. */
    public record Query(AutomationTrigger trigger, SegmentRule.Compiled conditions, int inactiveDays, int maxAgeDays, OffsetDateTime now) {}

    /** Matched now, of which already queued, and (consumers) with push consent. */
    public record Counts(long matched, long alreadyEnrolled, long pushConsented) {}

    private static final String WINDOW = " AND c.anchor <= CAST(:now AS timestamptz) AND c.anchor > CAST(:now AS timestamptz) - make_interval(days => :maxAge)";

    private final JdbcClient jdbc;

    private final GlobalSwitches switches;

    AutomationTriggerRepository(JdbcClient jdbc, GlobalSwitches switches) {
        this.jdbc = jdbc;
        this.switches = switches;
    }

    /** Queues new occurrences (at most {@code limit}); the unique key drops any that are already queued. */
    public int enroll(UUID automationId, int version, int delayMinutes, Query q, int limit) {
        Map<String, Object> params = params(q);
        params.put("a", automationId);
        params.put("v", version);
        params.put("delay", delayMinutes);
        params.put("type", q.trigger().subject().name().toLowerCase(java.util.Locale.ROOT));
        return jdbc.sql("""
                INSERT INTO mkt_automation_job (id, automation_id, version, subject_type, subject_ref, occurrence_key, due_at, next_attempt_at)
                SELECT gen_random_uuid(), :a, :v, :type, c.ref, c.occ,
                       greatest(c.anchor + make_interval(mins => :delay), CAST(:now AS timestamptz)),
                       greatest(c.anchor + make_interval(mins => :delay), CAST(:now AS timestamptz))
                """ + from(q) + WINDOW + """
                 AND NOT EXISTS (SELECT 1 FROM mkt_automation_job j WHERE j.automation_id = :a AND j.subject_ref = c.ref AND j.occurrence_key = c.occ)
                ORDER BY c.anchor LIMIT\s""" + Math.min(Math.max(limit, 0), 5000) + " ON CONFLICT DO NOTHING").params(params).update();
    }

    /** Re-check before acting: the trigger and the conditions must still hold for this occurrence. */
    public boolean stillApplies(Query q, String ref, String occurrence) {
        Map<String, Object> params = params(q);
        params.put("ref", ref);
        params.put("occ", occurrence);
        return jdbc.sql("SELECT 1 " + from(q) + " AND c.ref = :ref AND c.occ = :occ LIMIT 1").params(params).query(Integer.class).optional().isPresent();
    }

    /** Read only. {@code automationId} may be null (an unsaved definition). */
    public Counts count(Query q, UUID automationId) {
        Map<String, Object> params = params(q);
        params.put("a", automationId);
        String consented = q.trigger().subject().audience()
                .map(a -> "count(DISTINCT c.ref) FILTER (WHERE EXISTS (SELECT 1 FROM (SELECT c.ref AS subject) u WHERE "
                        + AudienceQueries.consented(a, switches) + "))")
                .orElse("0");
        return jdbc.sql("SELECT count(DISTINCT c.ref), count(DISTINCT c.ref) FILTER (WHERE EXISTS (SELECT 1 FROM mkt_automation_job j "
                        + "WHERE j.automation_id = CAST(:a AS uuid) AND j.subject_ref = c.ref AND j.occurrence_key = c.occ)), " + consented + " "
                        + from(q) + WINDOW)
                .params(params).query((rs, n) -> new Counts(rs.getLong(1), rs.getLong(2), rs.getLong(3))).single();
    }

    private static Map<String, Object> params(Query q) {
        Map<String, Object> params = new HashMap<>(q.conditions().params());
        params.put("now", q.now());
        params.put("maxAge", q.maxAgeDays());
        params.put("days", q.inactiveDays());
        return params;
    }

    private static String from(Query q) {
        String attributes = switch (q.trigger().subject()) {
            case CONSUMER -> """
                    SELECT (SELECT count(*) FROM booking_request b WHERE b.consumer_subject = c.ref AND b.status = 'completed') AS orders_completed,
                           (SELECT floor(extract(epoch FROM (CAST(:now AS timestamptz) - max(b.slot_start))) / 86400)::int
                              FROM booking_request b WHERE b.consumer_subject = c.ref AND b.status = 'completed') AS days_since_last_order,
                           (SELECT p.city FROM user_profile p WHERE p.subject = c.ref) AS city""";
            case PARTNER -> """
                    SELECT (SELECT count(*) FROM service_offer o WHERE o.partner_id::text = c.ref AND o.active) AS active_services,
                           (SELECT count(*) FROM specialist s WHERE s.partner_id::text = c.ref AND s.active) AS active_specialists,
                           (SELECT count(*) FROM booking_request b WHERE b.partner_id::text = c.ref AND b.status = 'completed') AS completed_orders""";
            case SPECIALIST -> """
                    SELECT (SELECT count(*) FROM service_offer o JOIN specialist s ON s.partner_id = o.partner_id
                              WHERE s.id::text = c.ref AND o.active) AS partner_active_services,
                           (SELECT count(*) FROM booking_request b JOIN specialist s ON s.partner_id = b.partner_id
                              WHERE s.id::text = c.ref AND b.status = 'completed') AS partner_completed_orders""";
            case PRO_USER, BUSINESS_USER -> "SELECT * FROM (" + AudienceQueries.people(q.trigger().subject().audience().orElseThrow())
                    + ") a WHERE a.subject = c.ref";
        };
        return "FROM (" + candidates(q.trigger()) + ") c CROSS JOIN LATERAL (" + attributes + ") u WHERE (" + q.conditions().where() + ")";
    }

    private static String candidates(AutomationTrigger trigger) {
        return switch (trigger) {
            case CONSENTED_NO_ORDER -> """
                    SELECT k.subject AS ref, 'consented_no_order' AS occ, k.updated_at AS anchor FROM mkt_consent k
                    WHERE k.channel = 'push' AND k.granted AND home_consent_allowed(k.subject, 'CLIENT', 'push')
                      AND NOT EXISTS (SELECT 1 FROM booking_request b WHERE b.consumer_subject = k.subject)""";
            case CHECKOUT_NOT_COMPLETED -> """
                    SELECT d.owner_subject AS ref, 'checkout:' || d.offer_id AS occ, d.updated_at AS anchor FROM order_draft d
                    WHERE NOT EXISTS (SELECT 1 FROM booking_request b WHERE b.consumer_subject = d.owner_subject
                                        AND b.offer_id = d.offer_id AND b.created_at >= d.updated_at)""";
            case INACTIVE_CUSTOMER -> """
                    SELECT consumer_subject AS ref,
                           'inactive:' || floor(extract(epoch FROM max(completed_at) FILTER (WHERE status = 'completed')))::bigint AS occ,
                           max(completed_at) FILTER (WHERE status = 'completed') + make_interval(days => :days) AS anchor
                    FROM booking_request GROUP BY consumer_subject
                    HAVING count(completed_at) FILTER (WHERE status = 'completed') > 0
                       AND NOT bool_or(status NOT IN ('completed', 'cancelled', 'declined'))""";
            case ORDER_WITHOUT_REVIEW -> """
                    SELECT b.consumer_subject AS ref, 'order:' || b.id AS occ, b.completed_at AS anchor FROM booking_request b
                    WHERE b.status = 'completed' AND b.completed_at IS NOT NULL
                      AND NOT EXISTS (SELECT 1 FROM review r WHERE r.booking_id = b.id)""";
            case BUSINESS_WITHOUT_SERVICES -> """
                    SELECT p.id::text AS ref, 'without_services' AS occ, p.created_at AS anchor FROM partner p
                    WHERE NOT EXISTS (SELECT 1 FROM service_offer o WHERE o.partner_id = p.id AND o.active)""";
            case BUSINESS_WITHOUT_SPECIALISTS -> """
                    SELECT p.id::text AS ref, 'without_specialists' AS occ, p.created_at AS anchor FROM partner p
                    WHERE NOT EXISTS (SELECT 1 FROM specialist s WHERE s.partner_id = p.id AND s.active)""";
            case SPECIALIST_NOT_ACTIVATED -> """
                    SELECT s.id::text AS ref, 'not_activated' AS occ, s.created_at AS anchor FROM specialist s
                    WHERE s.active AND s.subject IS NULL""";
            case SPECIALIST_CONSENTED_NO_JOBS -> """
                    SELECT k.subject AS ref, 'no_jobs' AS occ, k.updated_at AS anchor FROM mkt_audience_consent k
                    WHERE k.audience = 'PRO' AND k.channel = 'push' AND k.granted AND home_consent_allowed(k.subject, 'PRO', 'push')
                      AND EXISTS (SELECT 1 FROM specialist s WHERE s.subject = k.subject AND s.active AND NOT s.restricted
                                    AND NOT EXISTS (SELECT 1 FROM booking_request b WHERE b.specialist_id = s.id AND b.status = 'completed'))""";
            case BUSINESS_USER_WITHOUT_SERVICES -> """
                    SELECT k.subject AS ref, 'without_services' AS occ, k.updated_at AS anchor FROM mkt_audience_consent k
                    WHERE k.audience = 'BUSINESS' AND k.channel = 'push' AND k.granted AND home_consent_allowed(k.subject, 'BUSINESS', 'push')
                      AND EXISTS (SELECT 1 FROM partner_member pm WHERE pm.subject = k.subject
                                    AND NOT EXISTS (SELECT 1 FROM service_offer o WHERE o.partner_id = pm.partner_id AND o.active))""";
            case REGISTERED_NO_ORDER, BEAUTY_BOOKING_NOT_COMPLETED -> throw new IllegalStateException("No data for " + trigger.code());
        };
    }
}
