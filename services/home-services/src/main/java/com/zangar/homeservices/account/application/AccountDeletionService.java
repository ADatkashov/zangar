package com.zangar.homeservices.account.application;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.account.infrastructure.AccountDeletionRepository;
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

    private final AccountDeletionRepository requests;
    private final IdentityAdminClient identities;
    private final PhotoStorage storage;
    private final OperatorDirectory operators;
    private final Clock clock;
    private final Duration grace;
    private final TransactionTemplate transaction;
    private final SecurityEvents events;

    public AccountDeletionService(AccountDeletionRepository requests, IdentityAdminClient identities, PhotoStorage storage, OperatorDirectory operators, Clock clock,
                           @Value("${zangar.account-deletion.grace-days:30}") int graceDays, PlatformTransactionManager transactions, SecurityEvents events) {
        if (graceDays < 0 || graceDays > 365) throw new IllegalStateException("zangar.account-deletion.grace-days must be 0..365");
        this.requests = requests;
        this.identities = identities;
        this.storage = storage;
        this.operators = operators;
        this.clock = clock;
        this.events = events;
        this.grace = Duration.ofDays(graceDays);
        this.transaction = new TransactionTemplate(transactions);
    }

    private static final DeletionView NONE = new DeletionView("none", null, null);

    public DeletionView status(String subject) {
        return requests.pending(subject).orElse(NONE);
    }

    /** Idempotent: a pending request keeps its dates. */
    @Transactional
    public DeletionView request(String subject) {
        if (requests.hasActiveOrders(subject)) {
            throw new ApiException(HttpStatus.CONFLICT, "active_orders", "Finish or cancel your active orders first");
        }
        OffsetDateTime now = now();
        boolean pending = requests.pending(subject).isPresent();
        requests.request(subject, now, now.plus(grace));
        if (!pending) {
            events.record(SecurityEvents.Event.of(SecurityEvents.Type.ACCOUNT_DELETION_REQUESTED, "account.deletion_request", "account", subject));
        }
        return status(subject);
    }

    @Transactional
    public DeletionView cancel(String subject) {
        requests.cancel(subject, now());
        return NONE;
    }

    /** Executes due requests, each in its own transaction so that one failure does not stop the others. */
    int executeDue() {
        List<String> due = requests.due(now(), BATCH);
        int completed = 0;
        for (String subject : due) {
            try {
                // Recorded outside the deletion transaction: a failing request moves behind the ones not tried yet.
                requests.attempted(subject, now());
                if (Boolean.TRUE.equals(transaction.execute(t -> execute(subject)))) completed++;
            } catch (RuntimeException e) {
                log.warn("account deletion failed, will retry: {}", e.getClass().getSimpleName()); // no subject or data in logs
            }
        }
        return completed;
    }

    private boolean execute(String subject) {
        // The lock makes a concurrent cancel wait; a request cancelled in the meantime is left alone.
        if (!requests.lockDue(subject, now())) return false;
        if (requests.hasActiveOrders(subject)) return false;
        if (hasStaffRole(subject)) {
            // One Identity user serves all apps: disabling it would lock the person out of their work account.
            log.warn("account deletion needs manual handling: the user also has a business, specialist or operator role");
            return false;
        }
        identities.disableUser(subject); // first: when Identity is unavailable nothing is deleted
        requests.avatarKeys(subject).forEach(storage::deleteImage); // a storage failure aborts this request
        requests.unattachedReviewPhotoKeys(subject).forEach(storage::deleteImage);
        requests.unattachedOrderPhotoKeys(subject).forEach(storage::deleteImage);
        requests.purge(subject);
        requests.complete(subject, now());
        return true;
    }

    private boolean hasStaffRole(String subject) {
        return operators.isBootstrap(subject) || requests.isStaffMember(subject);
    }

    private OffsetDateTime now() {
        return OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).truncatedTo(ChronoUnit.MICROS);
    }
}
