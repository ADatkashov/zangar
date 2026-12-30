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
    /** Rows that live on the shard of a city: asked on every shard. */
    private static final Map<String, String> CITY = ordered(
            "orders", """
                    SELECT id, order_number, status, slot_start, street, apartment, entrance, floor, address_comment,
                           latitude, longitude, note, urgent, materials_needed, price_type, price_from, currency,
                           cancel_reason_category, created_at, completed_at
                    FROM booking_request WHERE consumer_subject = :s ORDER BY created_at""",
            "reviews", """
                    SELECT booking_id, rating, comment, punctual, quality, tidy, published, created_at
                    FROM review WHERE consumer_subject = :s ORDER BY created_at""",
            "disputes", """
                    SELECT id, booking_id, reason, description, status, created_at
                    FROM dispute WHERE consumer_subject = :s ORDER BY created_at""",
            "disputeMessages", """
                    SELECT dispute_id, body, created_at FROM dispute_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at""",
            "orderChatMessages", """
                    SELECT booking_id, body, created_at FROM order_chat_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at""",
            "payments", """
                    SELECT order_id, mode, method, status, amount_tenge, refunded_tenge, currency, created_at
                    FROM payment_intent WHERE consumer_subject = :s ORDER BY created_at""",
            "orderDrafts", "SELECT offer_id, payload, updated_at FROM order_draft WHERE owner_subject = :s",
            "favoriteServices", "SELECT offer_id, created_at FROM user_favorite WHERE subject = :s",
            "favoriteSpecialists", "SELECT specialist_id, created_at FROM user_favorite_master WHERE subject = :s",
            "viewedServices", "SELECT offer_id, viewed_at FROM user_service_view WHERE subject = :s",
            "uploadedPhotos", """
                    SELECT 'order' AS kind, content_type, size_bytes, created_at FROM order_photo WHERE owner_subject = :s
                    UNION ALL SELECT 'review', content_type, size_bytes, created_at FROM review_photo WHERE owner_subject = :s
                    UNION ALL SELECT 'thread', content_type, size_bytes, created_at FROM thread_photo WHERE owner_subject = :s""");

    /** Rows that the primary shard owns. */
    private static final Map<String, String> PERSON = ordered(
            "profile", "SELECT display_name, surname, city, updated_at FROM user_profile WHERE subject = :s",
            "avatar", "SELECT content_type, size_bytes, status, created_at FROM user_avatar WHERE subject = :s",
            "addresses", """
                    SELECT label, street, apartment, entrance, floor, comment, latitude, longitude, created_at, updated_at
                    FROM user_address WHERE owner_subject = :s ORDER BY created_at""",
            "supportRequests", """
                    SELECT id, category, booking_id, message, status, created_at
                    FROM support_request WHERE owner_subject = :s ORDER BY created_at""",
            "supportMessages", """
                    SELECT support_id, body, created_at FROM support_message
                    WHERE author_subject = :s AND author_role = 'consumer' ORDER BY created_at""",
            "savedPaymentMethods", "SELECT brand, last4, is_default, created_at FROM payment_method WHERE consumer_subject = :s",
            "marketingConsent", "SELECT channel, granted, updated_at FROM mkt_consent WHERE subject = :s",
            "marketingDelivery", """
                    SELECT quiet_start_minute, quiet_end_minute, max_per_week, updated_at
                    FROM mkt_delivery_pref WHERE subject = :s""",
            "legalAcceptances", "SELECT document, version, accepted_at FROM legal_acceptance WHERE subject = :s ORDER BY accepted_at",
            "notificationPreferences", """
                    SELECT app, push_enabled, hide_details, orders_enabled, reminders_enabled, support_enabled, updated_at
                    FROM notification_preference WHERE subject = :s""",
            "notificationDevices", "SELECT app, platform, locale, updated_at FROM notification_device WHERE subject = :s",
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

    /** One JSON array per name. */
    public Map<String, String> cityData(String subject) {
        return arrays(CITY, subject);
    }

    public Map<String, String> personData(String subject) {
        return arrays(PERSON, subject);
    }

    private Map<String, String> arrays(Map<String, String> queries, String subject) {
        Map<String, String> result = new LinkedHashMap<>();
        queries.forEach((name, query) -> result.put(name,
                jdbc.sql("SELECT coalesce(json_agg(r), '[]')::text FROM (" + query + ") r")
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

    public void exported(String subject, OffsetDateTime now) {
        jdbc.sql("INSERT INTO account_data_export(subject, exported_at) VALUES (:s, :n)").param("s", subject).param("n", now).update();
    }

    /** Other shards that hold data of this domain; known to the primary only. */
    public List<String> peerShards() {
        return jdbc.sql("SELECT peer FROM home_replica_peer").query(String.class).list();
    }

    public boolean onReadCopy() {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM home_read_copy)").query(Boolean.class).single();
    }
}
