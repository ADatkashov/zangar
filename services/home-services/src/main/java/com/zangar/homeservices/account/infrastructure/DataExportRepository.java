package com.zangar.homeservices.account.infrastructure;

import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * The statements of a person's own data export. Every column is named: keys of stored files, push tokens, provider
 * references and what staff or other people wrote are not selected.
 */
@Repository
public class DataExportRepository {
    /** Rows that live on the shard of a city: asked on every shard. Each list is newest first, so a cut keeps the newest. */
    private static final Map<String, String> CITY = ordered(
            "orders", """
                    SELECT b.id, b.order_number, b.offer_id, o.title AS service_title, b.status, b.slot_start, b.street,
                           b.apartment, b.entrance, b.floor, b.address_comment, b.latitude, b.longitude, b.note, b.urgent,
                           b.materials_needed, b.price_type, b.price_from, b.currency, b.cancel_reason_category, b.created_at,
                           b.completed_at
                    FROM booking_request b LEFT JOIN service_offer o ON o.id = b.offer_id
                    WHERE b.consumer_subject = :s ORDER BY b.created_at DESC""",
            "estimates", """
                    SELECT e.id, e.booking_id, e.kind, e.title, e.amount_tenge, e.status, e.revision, e.created_at, e.decided_at,
                           (SELECT coalesce(jsonb_agg(v - 'note'), '[]'::jsonb) FROM jsonb_array_elements(e.previous_revisions) v)
                               AS previous_revisions
                    FROM estimate e JOIN booking_request b ON b.id = e.booking_id
                    WHERE b.consumer_subject = :s ORDER BY e.created_at DESC""",
            "estimateLines", """
                    SELECT l.estimate_id, l.position, l.kind, l.title, l.qty, l.unit, l.unit_price_tenge, l.line_total_tenge
                    FROM estimate_line l JOIN estimate e ON e.id = l.estimate_id JOIN booking_request b ON b.id = e.booking_id
                    WHERE b.consumer_subject = :s ORDER BY e.created_at DESC, l.position""",
            "completionConfirmations", """
                    SELECT booking_id, confirmed_at FROM completion_confirmation
                    WHERE consumer_subject = :s ORDER BY confirmed_at DESC""",
            "reviews", """
                    SELECT booking_id, rating, comment, punctual, quality, tidy, published, created_at
                    FROM review WHERE consumer_subject = :s ORDER BY created_at DESC""",
            "disputes", """
                    SELECT id, booking_id, reason, description, status, created_at
                    FROM dispute WHERE consumer_subject = :s ORDER BY created_at DESC""",
            "disputeMessages", """
                    SELECT dispute_id, body, created_at FROM dispute_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at DESC""",
            "orderChatMessages", """
                    SELECT booking_id, body, created_at FROM order_chat_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at DESC""",
            "payments", """
                    SELECT order_id, mode, method, status, amount_tenge, refunded_tenge, currency, created_at
                    FROM payment_intent WHERE consumer_subject = :s ORDER BY created_at DESC""",
            "orderDrafts", "SELECT offer_id, payload, updated_at FROM order_draft WHERE owner_subject = :s ORDER BY updated_at DESC",
            // As the restricted person sees them: no internal reason, lift note or staff identity.
            "restrictions", """
                    SELECT r.id, r.subject_type,
                           CASE WHEN r.lifted_at IS NULL AND (r.expires_at IS NULL OR r.expires_at > clock_timestamp())
                                THEN 'active' ELSE 'ended' END AS status,
                           r.lift_kind, r.party_note, r.created_at, r.expires_at, r.lifted_at
                    FROM account_restriction r
                    WHERE (r.subject_type = 'client' AND r.subject_id = :s)
                       OR (r.subject_type = 'specialist' AND r.subject_id IN (SELECT id::text FROM specialist WHERE subject = :s))
                       OR r.id IN (SELECT restriction_id FROM restriction_appeal WHERE created_by = :s)
                    ORDER BY r.created_at DESC""",
            "restrictionAppeals", """
                    SELECT restriction_id, message, status, created_at, decided_at, decision_reason
                    FROM restriction_appeal WHERE created_by = :s ORDER BY created_at DESC""",
            // The decision reason only while the person can still see the request in an app.
            "verificationRequests", """
                    SELECT v.id, v.subject_type, v.type,
                           CASE WHEN v.status = 'APPROVED' AND v.expires_at <= clock_timestamp() THEN 'EXPIRED'
                                ELSE v.status END AS status,
                           v.created_at, v.submitted_at, v.decided_at, v.expires_at,
                           CASE WHEN (v.subject_type = 'specialist'
                                      AND v.subject_id IN (SELECT id FROM specialist WHERE subject = :s))
                                  OR (v.subject_type = 'company'
                                      AND v.subject_id IN (SELECT partner_id FROM partner_member WHERE subject = :s))
                                THEN v.decision_reason END AS reason
                    FROM verification_request v
                    WHERE v.submitted_by = :s
                       OR (v.subject_type = 'specialist' AND v.subject_id IN (SELECT id FROM specialist WHERE subject = :s))
                    ORDER BY v.created_at DESC""",
            "verificationAppeals", """
                    SELECT request_id, reason AS message, created_at FROM verification_event
                    WHERE actor_subject = :s AND action = 'APPEALED' ORDER BY created_at DESC""",
            "favoriteServices", "SELECT offer_id, created_at FROM user_favorite WHERE subject = :s ORDER BY created_at DESC",
            "favoriteSpecialists", """
                    SELECT specialist_id, created_at FROM user_favorite_master WHERE subject = :s ORDER BY created_at DESC""",
            "viewedServices", "SELECT offer_id, viewed_at FROM user_service_view WHERE subject = :s ORDER BY viewed_at DESC",
            // Thread photos only from the person's own customer threads: the same sign-in can also upload for a company.
            "uploadedPhotos", """
                    SELECT 'order' AS kind, content_type, size_bytes, created_at FROM order_photo WHERE owner_subject = :s
                    UNION ALL SELECT 'review', content_type, size_bytes, created_at FROM review_photo WHERE owner_subject = :s
                    UNION ALL SELECT 'thread', p.content_type, p.size_bytes, p.created_at FROM thread_photo p
                    WHERE p.owner_subject = :s
                      AND (EXISTS (SELECT 1 FROM dispute d WHERE d.id = p.dispute_id AND d.consumer_subject = :s)
                           OR EXISTS (SELECT 1 FROM support_request r WHERE r.id = p.support_request_id AND r.owner_subject = :s))
                      AND NOT EXISTS (SELECT 1 FROM dispute_message m
                                      WHERE m.id = p.dispute_message_id AND m.author_role <> 'consumer')
                      AND NOT EXISTS (SELECT 1 FROM support_message m
                                      WHERE m.id = p.support_message_id AND m.author_role <> 'consumer')
                    ORDER BY created_at DESC""");

    /** Rows that the primary shard owns. Other people in a referral and the funding split of a discount are left out. */
    private static final Map<String, String> PERSON = ordered(
            "profile", "SELECT display_name, surname, city, updated_at FROM user_profile WHERE subject = :s",
            "avatar", "SELECT content_type, size_bytes, status, created_at FROM user_avatar WHERE subject = :s",
            "addresses", """
                    SELECT label, street, apartment, entrance, floor, comment, latitude, longitude, created_at, updated_at
                    FROM user_address WHERE owner_subject = :s ORDER BY created_at DESC""",
            "supportRequests", """
                    SELECT id, category, booking_id, message, status, created_at
                    FROM support_request WHERE owner_subject = :s ORDER BY created_at DESC""",
            "supportMessages", """
                    SELECT support_id, body, created_at FROM support_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at DESC""",
            "savedPaymentMethods", """
                    SELECT brand, last4, is_default, created_at FROM payment_method
                    WHERE consumer_subject = :s ORDER BY created_at DESC""",
            "promoRedemptions", """
                    SELECT r.order_id, c.code, r.status, r.order_amount_tenge, r.discount_tenge, r.created_at
                    FROM mkt_promo_redemption r JOIN mkt_promo_code c ON c.id = r.promo_id
                    WHERE r.consumer_subject = :s ORDER BY r.created_at DESC""",
            "personalPromoCodes", """
                    SELECT code, kind, value, starts_at, ends_at FROM mkt_promo_code
                    WHERE personal_subject = :s ORDER BY created_at DESC""",
            "referrals", """
                    SELECT CASE WHEN referee_subject = :s THEN 'referee' ELSE 'referrer' END AS role, status,
                           CASE WHEN referee_subject = :s THEN qualifying_order_id END AS qualifying_order_id,
                           created_at, qualified_at
                    FROM mkt_referral WHERE referrer_subject = :s OR referee_subject = :s ORDER BY created_at DESC""",
            "referralRewards", """
                    SELECT role, amount_tenge, created_at FROM mkt_referral_reward
                    WHERE beneficiary = :s ORDER BY created_at DESC""",
            "attribution", """
                    SELECT source, medium, campaign_id, touched_at FROM mkt_attribution_touch
                    WHERE subject = :s ORDER BY touched_at DESC""",
            "experimentAssignments", """
                    SELECT e.key AS experiment, a.variant, a.assigned_at
                    FROM mkt_experiment_assignment a JOIN mkt_experiment e ON e.id = a.experiment_id
                    WHERE a.subject = :s ORDER BY a.assigned_at DESC""",
            "campaignSends", """
                    SELECT campaign_id, status, devices_sent, created_at FROM mkt_push_send
                    WHERE subject = :s ORDER BY created_at DESC""",
            "automatedMessages", """
                    SELECT status, outcome, due_at, created_at FROM mkt_automation_job
                    WHERE subject_type = 'consumer' AND subject_ref = :s ORDER BY created_at DESC""",
            "marketingConsent", "SELECT channel, granted, updated_at FROM mkt_consent WHERE subject = :s",
            "marketingDelivery", """
                    SELECT quiet_start_minute, quiet_end_minute, max_per_week, updated_at
                    FROM mkt_delivery_pref WHERE subject = :s""",
            "legalAcceptances", """
                    SELECT document, version, accepted_at FROM legal_acceptance WHERE subject = :s ORDER BY accepted_at DESC""",
            "notificationPreferences", """
                    SELECT app, push_enabled, hide_details, orders_enabled, reminders_enabled, support_enabled, updated_at
                    FROM notification_preference WHERE subject = :s""",
            "notificationDevices", """
                    SELECT app, platform, locale, updated_at FROM notification_device
                    WHERE subject = :s ORDER BY updated_at DESC""",
            "referralCode", "SELECT code, created_at FROM mkt_referral_code WHERE consumer_subject = :s",
            "businessApplication", """
                    SELECT status, first_name, last_name, patronymic, email, position, phone, accepted_policy, accepted_at
                    FROM business_application WHERE subject = :s""",
            "accountDeletion", """
                    SELECT status, requested_at, scheduled_for, cancelled_at, completed_at
                    FROM account_deletion_request WHERE subject = :s""");

    private final JdbcClient jdbc;

    DataExportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static Map<String, String> ordered(String... namesAndQueries) {
        Map<String, String> map = new LinkedHashMap<>();
        for (int i = 0; i < namesAndQueries.length; i += 2) map.put(namesAndQueries[i], namesAndQueries[i + 1]);
        return map;
    }

    /** One JSON array per name, at most {@code limit} rows each. */
    public Map<String, String> cityData(String subject, int limit) {
        return arrays(CITY, subject, limit);
    }

    public Map<String, String> personData(String subject, int limit) {
        return arrays(PERSON, subject, limit);
    }

    private Map<String, String> arrays(Map<String, String> queries, String subject, int limit) {
        Map<String, String> result = new LinkedHashMap<>();
        queries.forEach((name, query) -> result.put(name,
                jdbc.sql("SELECT coalesce(json_agg(r), '[]')::text FROM (SELECT * FROM (" + query + ") q LIMIT " + limit + ") r")
                        .param("s", subject).query(String.class).single()));
        return result;
    }

    /** Takes a transaction lock on the subject, so that parallel requests cannot pass the limit together. */
    public long exportsSince(String subject, OffsetDateTime since) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended('account_data_export:' || :s, 0))").param("s", subject)
                .query(rs -> {});
        return jdbc.sql("SELECT count(*) FROM account_data_export WHERE subject = :s AND exported_at > :t")
                .param("s", subject).param("t", since).query(Long.class).single();
    }

    /** Returns the id, so that a failed export can give its attempt back. */
    public long exported(String subject, OffsetDateTime now) {
        return jdbc.sql("INSERT INTO account_data_export(subject, exported_at) VALUES (:s, :n) RETURNING id")
                .param("s", subject).param("n", now).query(Long.class).single();
    }

    public void release(long id) {
        jdbc.sql("DELETE FROM account_data_export WHERE id = :id").param("id", id).update();
    }

    /** Other shards that hold data of this domain; known to the primary only. */
    public List<String> peerShards() {
        return jdbc.sql("SELECT peer FROM home_replica_peer").query(String.class).list();
    }

    public boolean onReadCopy() {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM home_read_copy)").query(Boolean.class).single();
    }
}
