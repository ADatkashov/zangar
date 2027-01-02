package com.zangar.homeservices.account.infrastructure;

import com.zangar.homeservices.account.application.DeletionView;
import com.zangar.homeservices.account.domain.DeletionRequestRow;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Deletion requests and the statements that execute one. */
@Repository
public class AccountDeletionRepository {
    private final JdbcClient jdbc;

    AccountDeletionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public long count(String status) {
        return jdbc.sql("SELECT count(*) FROM account_deletion_request WHERE CAST(:t AS text) IS NULL OR status = :t")
                .param("t", status).query(Long.class).single();
    }

    /** Oldest due first for pending requests; the subject keeps the order stable between pages. */
    public List<DeletionRequestRow> page(String status, int limit, int offset) {
        return jdbc.sql("""
                SELECT subject, status, requested_at, scheduled_for, last_attempt_at, cancelled_at, completed_at
                FROM account_deletion_request WHERE CAST(:t AS text) IS NULL OR status = :t
                ORDER BY (status <> 'pending'), scheduled_for, subject LIMIT :l OFFSET :o""")
                .param("t", status).param("l", limit).param("o", offset)
                .query((rs, n) -> new DeletionRequestRow(rs.getString(1), rs.getString(2), at(rs.getObject(3, OffsetDateTime.class)),
                        at(rs.getObject(4, OffsetDateTime.class)), at(rs.getObject(5, OffsetDateTime.class)),
                        at(rs.getObject(6, OffsetDateTime.class)), at(rs.getObject(7, OffsetDateTime.class))))
                .list();
    }

    private static String at(OffsetDateTime time) {
        return time == null ? null : time.toInstant().toString();
    }

    public Optional<DeletionView> pending(String subject) {
        return jdbc.sql("SELECT requested_at, scheduled_for FROM account_deletion_request WHERE subject = :s AND status = 'pending'")
                .param("s", subject)
                .query((rs, n) -> new DeletionView("pending", rs.getObject(1, OffsetDateTime.class).toInstant().toString(),
                        rs.getObject(2, OffsetDateTime.class).toInstant().toString()))
                .optional();
    }

    public void request(String subject, OffsetDateTime now, OffsetDateTime scheduledFor) {
        jdbc.sql("""
                INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for) VALUES (:s, 'pending', :r, :f)
                ON CONFLICT (subject) DO UPDATE SET status = 'pending', requested_at = EXCLUDED.requested_at,
                    scheduled_for = EXCLUDED.scheduled_for, last_attempt_at = NULL, cancelled_at = NULL, completed_at = NULL
                WHERE account_deletion_request.status <> 'pending'""")
                .param("s", subject).param("r", now).param("f", scheduledFor).update();
    }

    public void cancel(String subject, OffsetDateTime now) {
        jdbc.sql("UPDATE account_deletion_request SET status = 'cancelled', cancelled_at = :n WHERE subject = :s AND status = 'pending'")
                .param("s", subject).param("n", now).update();
    }

    public List<String> due(OffsetDateTime now, int batch) {
        return jdbc.sql("SELECT subject FROM account_deletion_request WHERE status = 'pending' AND scheduled_for <= :n "
                        + "ORDER BY last_attempt_at NULLS FIRST, scheduled_for LIMIT " + batch)
                .param("n", now).query(String.class).list();
    }

    public void attempted(String subject, OffsetDateTime now) {
        jdbc.sql("UPDATE account_deletion_request SET last_attempt_at = :n WHERE subject = :s").param("n", now).param("s", subject).update();
    }

    /** Locks the request when it is still pending and due. */
    public boolean lockDue(String subject, OffsetDateTime now) {
        return jdbc.sql("SELECT 1 FROM account_deletion_request WHERE subject = :s AND status = 'pending' AND scheduled_for <= :n FOR UPDATE")
                .param("s", subject).param("n", now).query(Integer.class).optional().isPresent();
    }

    public List<String> avatarKeys(String subject) {
        return keys("SELECT storage_key FROM user_avatar WHERE subject = :s", subject);
    }

    public List<String> unattachedReviewPhotoKeys(String subject) {
        return keys("SELECT storage_key FROM review_photo WHERE owner_subject = :s AND review_id IS NULL", subject);
    }

    public List<String> unattachedOrderPhotoKeys(String subject) {
        return keys("SELECT storage_key FROM order_photo WHERE owner_subject = :s AND booking_id IS NULL", subject);
    }

    private List<String> keys(String query, String subject) {
        return jdbc.sql(query).param("s", subject).query(String.class).list();
    }

    /** The person's rows that live on the shard of a city; business records stay. */
    public void purgeCityData(String subject) {
        delete(subject, List.of(
                "DELETE FROM review_photo WHERE owner_subject = :s AND review_id IS NULL AND city_open(city_id)",
                "DELETE FROM order_photo WHERE owner_subject = :s AND booking_id IS NULL AND city_open(city_id)",
                "DELETE FROM user_favorite WHERE subject = :s AND city_open(city_id)",
                "DELETE FROM user_service_view WHERE subject = :s AND city_open(city_id)",
                "DELETE FROM user_favorite_master WHERE subject = :s AND city_open(city_id)",
                "DELETE FROM order_draft WHERE owner_subject = :s AND city_open(city_id)",
                // Restriction history stays; the text by and about the person goes. Records live where they were written.
                """
                UPDATE restriction_appeal SET message = NULL, decision_reason = NULL, erased_at = clock_timestamp()
                WHERE erased_at IS NULL AND (created_by = :s OR restriction_id IN
                      (SELECT id FROM account_restriction WHERE subject_type = 'client' AND subject_id = :s))""",
                """
                UPDATE account_restriction SET reason = NULL, party_note = NULL, lift_reason = NULL, erased_at = clock_timestamp()
                WHERE erased_at IS NULL AND (subject_type = 'client' AND subject_id = :s
                      OR id IN (SELECT restriction_id FROM restriction_appeal WHERE created_by = :s))"""));
    }

    /** The person's rows that the primary shard owns; copies on other shards follow. */
    public void purgePersonData(String subject) {
        eraseBlockReason(subject);
        delete(subject, List.of(
                "DELETE FROM user_avatar WHERE subject = :s",
                "DELETE FROM user_profile WHERE subject = :s",
                "DELETE FROM user_address WHERE owner_subject = :s",
                "DELETE FROM payment_method WHERE consumer_subject = :s",
                "DELETE FROM notification_device WHERE subject = :s",
                "DELETE FROM mkt_automation_job WHERE subject_type IN ('consumer', 'pro_user', 'business_user') AND subject_ref = :s",
                "DELETE FROM mkt_audience_consent WHERE subject = :s",
                "DELETE FROM mkt_audience_delivery_pref WHERE subject = :s",
                "DELETE FROM mkt_audience_member WHERE subject = :s",
                "DELETE FROM mkt_consent WHERE subject = :s",
                "DELETE FROM mkt_delivery_pref WHERE subject = :s",
                // V123: the database allows removing an acceptance only while the request is still pending.
                "DELETE FROM legal_acceptance WHERE subject = :s",
                "DELETE FROM account_data_export WHERE subject = :s"));
    }

    /** A block stays in force without its note. Replaced, not updated: the runtime role may not update the table. */
    private void eraseBlockReason(String subject) {
        jdbc.sql("SELECT blocked_by, blocked_at FROM control_client_block WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new Object[] {rs.getString(1), rs.getObject(2, OffsetDateTime.class)}).optional()
                .ifPresent(block -> {
                    delete(subject, List.of("DELETE FROM control_client_block WHERE subject = :s"));
                    jdbc.sql("INSERT INTO control_client_block (subject, reason, blocked_by, blocked_at) VALUES (:s, 'erased', :by, :at)")
                            .param("s", subject).param("by", block[0]).param("at", block[1]).update();
                });
    }

    private void delete(String subject, List<String> statements) {
        for (String statement : statements) {
            jdbc.sql(statement).param("s", subject).update();
        }
    }

    /**
     * True when the account was erased: a token that is still valid must not write anything new, nothing would remove it.
     * The share lock waits for a deletion that is being executed; call it in the transaction of the write.
     */
    public boolean erased(String subject) {
        return jdbc.sql("SELECT status FROM account_deletion_request WHERE subject = :s FOR SHARE")
                .param("s", subject).query(String.class).optional().filter("completed"::equals).isPresent();
    }

    public void complete(String subject, OffsetDateTime now) {
        jdbc.sql("UPDATE account_deletion_request SET status = 'completed', completed_at = :n WHERE subject = :s")
                .param("s", subject).param("n", now).update();
    }

    public boolean hasActiveOrders(String subject) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s "
                        + "AND status NOT IN ('completed', 'cancelled', 'declined'))")
                .param("s", subject).query(Boolean.class).single();
    }

    /** Other shards that hold data of this domain; known to the primary only. */
    public List<String> peerShards() {
        return jdbc.sql("SELECT peer FROM home_replica_peer").query(String.class).list();
    }

    public boolean cityMoveRunning() {
        return jdbc.sql("SELECT home_city_move_running()").query(Boolean.class).single();
    }

    public boolean isStaffMember(String subject) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM partner_member WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM specialist WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM control_operator WHERE subject = :s)""")
                .param("s", subject).query(Boolean.class).single();
    }
}
