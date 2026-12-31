package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.shared.GlobalSwitches;

/**
 * The people of each audience, one row per (subject, direction), with the attributes segment rules may name. Only data this
 * service holds: customers, its own specialists and business members, and whatever another service fed into
 * {@code mkt_audience_member}. All SQL here is constant text.
 */
final class AudienceQueries {
    private static final String CLIENT = """
            SELECT s.subject, coalesce(o.n, 0) AS orders_completed, p.city,
                   CASE WHEN o.last_at IS NULL THEN NULL
                        ELSE floor(extract(epoch FROM (now() - o.last_at)) / 86400)::int END AS days_since_last_order,
                   CASE WHEN o.subject IS NULL THEN NULL ELSE 'home_services' END AS direction
            FROM (SELECT subject FROM user_profile UNION SELECT consumer_subject FROM booking_request) s
            LEFT JOIN user_profile p ON p.subject = s.subject
            LEFT JOIN (SELECT consumer_subject AS subject, count(*) FILTER (WHERE status = 'completed') AS n,
                              max(slot_start) FILTER (WHERE status = 'completed') AS last_at
                       FROM booking_request GROUP BY consumer_subject) o ON o.subject = s.subject
            """;

    private static final String FED = """
            UNION ALL
            SELECT m.subject,
                   CASE WHEN m.orders_completed = 0 AND m.last_order_at IS NULL THEN NULL ELSE m.orders_completed END,
                   m.city,
                   CASE WHEN m.last_order_at IS NULL THEN NULL
                        ELSE floor(extract(epoch FROM (now() - m.last_order_at)) / 86400)::int END,
                   m.direction, m.status, NULL, NULL::bigint
            FROM mkt_audience_member m WHERE m.audience =\s""";

    private static final String PRO = """
            SELECT s.subject, coalesce(o.n, 0) AS orders_completed, p.city,
                   CASE WHEN o.last_at IS NULL THEN NULL
                        ELSE floor(extract(epoch FROM (now() - o.last_at)) / 86400)::int END AS days_since_last_order,
                   'home_services' AS direction,
                   CASE WHEN s.restricted THEN 'restricted' WHEN s.active THEN 'active' ELSE 'inactive' END AS status,
                   NULL::text AS role, 0::bigint AS active_offers
            FROM specialist s JOIN partner p ON p.id = s.partner_id
            LEFT JOIN (SELECT specialist_id, count(*) AS n, max(slot_start) AS last_at
                       FROM booking_request WHERE status = 'completed' GROUP BY specialist_id) o ON o.specialist_id = s.id
            WHERE s.subject IS NOT NULL
            """ + FED + "'PRO'";

    private static final String BUSINESS = """
            SELECT pm.subject, coalesce(o.n, 0) AS orders_completed, p.city,
                   CASE WHEN o.last_at IS NULL THEN NULL
                        ELSE floor(extract(epoch FROM (now() - o.last_at)) / 86400)::int END AS days_since_last_order,
                   'home_services' AS direction, 'active' AS status, pm.role,
                   (SELECT count(*) FROM service_offer f WHERE f.partner_id = p.id AND f.active) AS active_offers
            FROM partner_member pm JOIN partner p ON p.id = pm.partner_id
            LEFT JOIN (SELECT partner_id, count(*) AS n, max(slot_start) AS last_at
                       FROM booking_request WHERE status = 'completed' GROUP BY partner_id) o ON o.partner_id = p.id
            """ + FED + "'BUSINESS'";

    private AudienceQueries() {}

    static String people(Audience audience) {
        return switch (audience) {
            case CLIENT -> CLIENT;
            case PRO -> PRO;
            case BUSINESS -> BUSINESS;
        };
    }

    /**
     * SQL: the person {@code u.subject} agreed to marketing push as this audience, the platform published no withdrawal
     * for it, and no deletion is pending.
     */
    static String consented(Audience audience, GlobalSwitches switches) {
        String stored = audience == Audience.CLIENT
                ? "mkt_consent k WHERE k.subject = u.subject"
                : "mkt_audience_consent k WHERE k.subject = u.subject AND k.audience = '" + audience.name() + "'";
        return "EXISTS (SELECT 1 FROM " + stored + " AND k.channel = 'push' AND k.granted AND home_consent_allowed(k.subject, '"
                + audience.name() + "', 'push')" + switches.marketingHold("k.subject") + ")";
    }

    /** SQL: push is switched off altogether in this audience's app neither here nor on the platform. */
    static String pushOn(Audience audience) {
        return "NOT EXISTS (SELECT 1 FROM notification_preference n WHERE n.subject = u.subject AND n.app = '" + audience.app()
                + "' AND NOT n.push_enabled) AND home_notification_allowed(u.subject, '" + audience.app() + "', 'push')";
    }
}
