package com.zangar.homeservices.account.application;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.account.domain.PersonalDataErasure;
import com.zangar.homeservices.account.infrastructure.AccountDeletionRepository;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.shared.AccountErasure;
import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.function.BooleanSupplier;
import java.util.function.Supplier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Account deletion requests and their execution. Execution removes the person's own data and disables the sign-in;
 * orders, reviews and payments are business records and stay. Nothing is executed unless the sweeper is switched on.
 */
@Service
public class AccountDeletionService implements AccountErasure {
    private static final Logger log = LoggerFactory.getLogger(AccountDeletionService.class);
    private static final int BATCH = 100;

    private final AccountDeletionRepository requests;
    private final IdentityAdminClient identities;
    private final PhotoStorage storage;
    private final OperatorDirectory operators;
    private final Clock clock;
    private final Duration grace;
    private final TransactionTemplate transaction;
    /** Suspends the transaction on the primary shard, so that work on another shard can have its own. */
    private final TransactionTemplate outside;
    private final Shards shards;
    private final SecurityEvents events;
    private final GlobalSync global;
    private final List<PersonalDataErasure> erasures;

    public AccountDeletionService(AccountDeletionRepository requests, IdentityAdminClient identities, PhotoStorage storage, OperatorDirectory operators, Clock clock, Shards shards,
                           @Value("${zangar.account-deletion.grace-days:30}") int graceDays, PlatformTransactionManager transactions, SecurityEvents events, GlobalSync global,
                           List<PersonalDataErasure> erasures) {
        if (graceDays < 0 || graceDays > 365) throw new IllegalStateException("zangar.account-deletion.grace-days must be 0..365");
        this.requests = requests;
        this.identities = identities;
        this.storage = storage;
        this.operators = operators;
        this.clock = clock;
        this.events = events;
        this.global = global;
        this.erasures = erasures;
        this.grace = Duration.ofDays(graceDays);
        this.transaction = new TransactionTemplate(transactions);
        this.outside = new TransactionTemplate(transactions);
        this.outside.setPropagationBehavior(TransactionDefinition.PROPAGATION_NOT_SUPPORTED);
        this.shards = shards;
    }

    private static final DeletionView NONE = new DeletionView("none", null, null);

    public DeletionView status(String subject) {
        return requests.pending(subject).orElse(NONE);
    }

    /** Idempotent: a pending request keeps its dates. */
    public DeletionView request(String subject) {
        // Orders live on the shard of their city; asked before the transaction, which stays on the primary.
        if (shards.each(() -> requests.hasActiveOrders(subject)).contains(true)) {
            throw new ApiException(HttpStatus.CONFLICT, "active_orders", "Finish or cancel your active orders first");
        }
        return transaction.execute(t -> {
            OffsetDateTime now = now();
            boolean pending = requests.pending(subject).isPresent();
            requests.request(subject, now, now.plus(grace));
            if (!pending) {
                events.record(SecurityEvents.Event.of(SecurityEvents.Type.ACCOUNT_DELETION_REQUESTED, "account.deletion_request", "account", subject));
            }
            return status(subject);
        });
    }

    @Transactional
    public DeletionView cancel(String subject) {
        requests.cancel(subject, now());
        return NONE;
    }

    /** Executes due requests, each in its own transaction so that one failure does not stop the others. */
    int executeDue() {
        return shards.onPrimary(this::executeDueRequests);
    }

    private int executeDueRequests() {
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
        if (unreachableData()) return false;
        List<String> others = otherShards();
        if (anywhere(others, () -> requests.hasActiveOrders(subject))) return false;
        if (operators.isBootstrap(subject) || anywhere(others, () -> requests.isStaffMember(subject))) {
            // One Identity user serves all apps: disabling it would lock the person out of their work account.
            log.warn("account deletion needs manual handling: the user also has a business, specialist or operator role");
            return false;
        }
        // One Identity user serves every domain. With the identity channel on, only the platform knows whether the
        // person works elsewhere, so the sign-in is disabled once it has decided the erasure (ADR-025). Without it
        // only this service's own roles are checked, above.
        boolean waits = global.signInWaits();
        if (!waits) identities.disableUser(subject); // first: when Identity is unavailable nothing is deleted
        erase(subject, others);
        if (waits) global.accountPurged(subject);
        requests.complete(subject, now());
        return true;
    }

    private void erase(String subject, List<String> others) {
        requests.avatarKeys(subject).forEach(storage::deletePhoto); // a storage failure aborts this request
        // Every other shard erases in its own transaction. All of it can be repeated, and the request stays pending
        // until the primary commits.
        for (String code : others) {
            apart(code, () -> {
                deleteUnattachedPhotos(subject);
                requests.purgeCityData(subject);
                events.subjectErased(subject);
                global.personPurged(subject);
                return true;
            });
        }
        deleteUnattachedPhotos(subject);
        requests.purgeCityData(subject);
        erasures.forEach(e -> e.erase(subject));
        requests.purgePersonData(subject);
        events.subjectErased(subject);
        global.personPurged(subject);
    }

    @Override
    public Optional<String> obstacle(String subject) {
        if (unreachableData()) return Optional.of("shard_unreachable");
        List<String> others = otherShards();
        if (anywhere(others, () -> requests.hasActiveOrders(subject))) return Optional.of("active_orders");
        if (operators.isBootstrap(subject)) return Optional.of("operator_role");
        return anywhere(others, () -> requests.isStaffMember(subject)) ? Optional.of("staff_role") : Optional.empty();
    }

    @Override
    public void purge(String subject) {
        erase(subject, otherShards());
        requests.complete(subject, now());
    }

    @Override
    public void disableSignIn(String subject) {
        identities.disableUser(subject);
    }

    /** Erasing now would leave data behind, so the request waits. */
    private boolean unreachableData() {
        // A pinned instance, or a peer the registry does not list: rows there cannot be checked or erased from here.
        if (!shards.codes().containsAll(requests.peerShards())) {
            log.warn("account deletion needs manual handling: the domain has a shard this instance cannot reach");
            return true;
        }
        // Rows of a moving city take no writes; they would arrive on the new shard after the erasure.
        return requests.cityMoveRunning() || anywhere(otherShards(), requests::cityMoveRunning);
    }

    private void deleteUnattachedPhotos(String subject) {
        requests.unattachedReviewPhotoKeys(subject).forEach(storage::deletePhoto);
        requests.unattachedOrderPhotoKeys(subject).forEach(storage::deletePhoto);
    }

    private List<String> otherShards() {
        return shards.several() ? shards.codes().stream().filter(c -> !c.equals(shards.primary())).toList()
                : List.of();
    }

    private boolean anywhere(List<String> others, BooleanSupplier check) {
        return check.getAsBoolean() || others.stream().anyMatch(code -> apart(code, check::getAsBoolean));
    }

    private boolean apart(String code, Supplier<Boolean> work) {
        return Boolean.TRUE.equals(
                outside.execute(o -> shards.on(code, () -> transaction.execute(t -> work.get()))));
    }

    private OffsetDateTime now() {
        return OffsetDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).truncatedTo(ChronoUnit.MICROS);
    }
}
