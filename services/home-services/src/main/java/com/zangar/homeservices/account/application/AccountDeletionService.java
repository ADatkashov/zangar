package com.zangar.homeservices.account.application;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Account deletion requests and their execution. Execution removes the person's own data and disables the sign-in;
 * orders, reviews and payments are business records and stay. Nothing is executed unless the sweeper is switched on.
 */
@Service
public class AccountDeletionService {
    private static final Logger log = LoggerFactory.getLogger(AccountDeletionService.class);
    private static final int BATCH = 100;

    private final JdbcClient jdbc;
    private final IdentityAdminClient identities;
    private final PhotoStorage storage;
    private final OperatorDirectory operators;
    private final Clock clock;
    private final Duration grace;
    private final TransactionTemplate transaction;

    public AccountDeletionService(JdbcClient jdbc, IdentityAdminClient identities, PhotoStorage storage, OperatorDirectory operators, Clock clock,
                           @Value("${zangar.account-deletion.grace-days:30}") int graceDays, PlatformTransactionManager transactions) {
        if (graceDays < 0 || graceDays > 365) throw new IllegalStateException("zangar.account-deletion.grace-days must be 0..365");
        this.jdbc = jdbc;
        this.identities = identities;
        this.storage = storage;
        this.operators = operators;
        this.clock = clock;
        this.grace = Duration.ofDays(graceDays);
        this.transaction = new TransactionTemplate(transactions);
    }

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record DeletionView(String status, String requestedAt, String scheduledFor) {}

    private static final DeletionView NONE = new DeletionView("none", null, null);

    public DeletionView status(String subject) {
        return jdbc.sql("SELECT requested_at, scheduled_for FROM account_deletion_request WHERE subject = :s AND status = 'pending'")
                .param("s", subject)
                .query((rs, n) -> new DeletionView("pending", rs.getObject(1, OffsetDateTime.class).toInstant().toString(),
                        rs.getObject(2, OffsetDateTime.class).toInstant().toString()))
                .optional().orElse(NONE);
    }

    /** Idempotent: a pending request keeps its dates. */
    @Transactional
    public DeletionView request(String subject) {
        if (hasActiveOrders(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "active_orders", "Finish or cancel your active orders first");
        }
        OffsetDateTime now = now();
        jdbc.sql("""
                INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for) VALUES (:s, 'pending', :r, :f)
                ON CONFLICT (subject) DO UPDATE SET status = 'pending', requested_at = EXCLUDED.requested_at,
                    scheduled_for = EXCLUDED.scheduled_for, last_attempt_at = NULL, cancelled_at = NULL, completed_at = NULL
                WHERE account_deletion_request.status <> 'pending'""")
                .param("s", subject).param("r", now).param("f", now.plus(grace)).update();
        return status(subject);
    }

    @Transactional
    public DeletionView cancel(String subject) {
        jdbc.sql("UPDATE account_deletion_request SET status = 'cancelled', cancelled_at = :n WHERE subject = :s AND status = 'pending'")
                .param("s", subject).param("n", now()).update();
        return NONE;
    }

    /** Executes due requests, each in its own transaction so that one failure does not stop the others. */
    int executeDue() {
        List<String> due = jdbc.sql("SELECT subject FROM account_deletion_request WHERE status = 'pending' AND scheduled_for <= :n "
                        + "ORDER BY last_attempt_at NULLS FIRST, scheduled_for LIMIT " + BATCH)
                .param("n", now()).query(String.class).list();
        int completed = 0;
        for (String subject : due) {
            try {
                // Recorded outside the deletion transaction: a failing request moves behind the ones not tried yet.
                jdbc.sql("UPDATE account_deletion_request SET last_attempt_at = :n WHERE subject = :s").param("n", now()).param("s", subject).update();
                if (Boolean.TRUE.equals(transaction.execute(t -> execute(subject)))) completed++;
            } catch (RuntimeException e) {
                log.warn("account deletion failed, will retry: {}", e.getClass().getSimpleName()); // no subject or data in logs
            }
        }
        return completed;
    }

    private boolean execute(String subject) {
        // The lock makes a concurrent cancel wait; a request cancelled in the meantime is left alone.
        if (jdbc.sql("SELECT 1 FROM account_deletion_request WHERE subject = :s AND status = 'pending' AND scheduled_for <= :n FOR UPDATE")
                .param("s", subject).param("n", now()).query(Integer.class).optional().isEmpty()) return false;
        if (hasActiveOrders(subject)) return false;
        if (hasStaffRole(subject)) {
            // One Identity user serves all apps: disabling it would lock the person out of their work account.
            log.warn("account deletion needs manual handling: the user also has a business, specialist or operator role");
            return false;
        }
        identities.disableUser(subject); // first: when Identity is unavailable nothing is deleted
        removeObjects("SELECT storage_key FROM user_avatar WHERE subject = :s", subject);
        removeObjects("SELECT storage_key FROM review_photo WHERE owner_subject = :s AND review_id IS NULL", subject);
        removeObjects("SELECT storage_key FROM order_photo WHERE owner_subject = :s AND booking_id IS NULL", subject);
        for (String delete : List.of(
                "DELETE FROM user_avatar WHERE subject = :s",
                "DELETE FROM review_photo WHERE owner_subject = :s AND review_id IS NULL",
                "DELETE FROM order_photo WHERE owner_subject = :s AND booking_id IS NULL",
                "DELETE FROM user_profile WHERE subject = :s",
                "DELETE FROM user_address WHERE owner_subject = :s",
                "DELETE FROM user_favorite WHERE subject = :s",
                "DELETE FROM order_draft WHERE owner_subject = :s",
                "DELETE FROM payment_method WHERE consumer_subject = :s",
                "DELETE FROM notification_device WHERE subject = :s",
                "DELETE FROM mkt_consent WHERE subject = :s",
                "DELETE FROM mkt_delivery_pref WHERE subject = :s")) {
            jdbc.sql(delete).param("s", subject).update();
        }
        jdbc.sql("UPDATE account_deletion_request SET status = 'completed', completed_at = :n WHERE subject = :s")
                .param("s", subject).param("n", now()).update();
        return true;
    }

    /** A storage failure aborts this request; deleting a missing object succeeds, so the retry is safe. */
    private void removeObjects(String query, String subject) {
        jdbc.sql(query).param("s", subject).query(String.class).list().forEach(storage::deleteImage);
    }

    private boolean hasActiveOrders(String subject) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s "
                        + "AND status NOT IN ('completed', 'cancelled', 'declined'))")
                .param("s", subject).query(Boolean.class).single();
    }

    private boolean hasStaffRole(String subject) {
        return operators.isBootstrap(subject) || jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM partner_member WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM specialist WHERE subject = :s)
                    OR EXISTS (SELECT 1 FROM control_operator WHERE subject = :s)""")
                .param("s", subject).query(Boolean.class).single();
    }

    private OffsetDateTime now() {
        return OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).truncatedTo(ChronoUnit.MICROS);
    }
}
