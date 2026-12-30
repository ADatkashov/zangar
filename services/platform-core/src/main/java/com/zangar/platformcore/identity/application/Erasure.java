package com.zangar.platformcore.identity.application;

import com.zangar.globaldata.Envelope;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.identity.domain.RecordKind;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

/**
 * Account deletion on the platform. One domain's request is not enough: the person is erased only when every required
 * domain has purged or cleared them and none of those that have not purged holds a role for them. Until then the
 * request is an explicit pending state (table, gauges and an {@code erasure} aggregate on every domain stream).
 * Execution removes every table, every published aggregate and the staging copy in one transaction.
 */
public class Erasure {
    private final RecordStore records;
    private final ChoiceStore choices;
    private final ErasureStore erasures;
    private final Projector projector;
    private final List<SubjectHolder> holders;
    private final Set<String> required;

    public Erasure(RecordStore records, ChoiceStore choices, ErasureStore erasures, Projector projector,
            List<SubjectHolder> holders, Set<String> required) {
        this.records = records;
        this.choices = choices;
        this.erasures = erasures;
        this.projector = projector;
        this.holders = holders;
        this.required = required;
    }

    /** The sending domain has purged the person and asks for the same everywhere. Safe to repeat. */
    public void erase(Envelope event) {
        records.lock();
        String subject = subject(event);
        if (erasures.erased(subject)) {
            erasures.acknowledge(subject, event.source());
            execute(subject, event.source());
            return;
        }
        erasures.request(subject, event.source());
        erasures.answer(subject, event.source(), "erased", null, event.occurredAt());
        evaluate(subject);
    }

    /** A domain's answer to a pending request: nothing against it, or refused for now with a reason code. */
    public void answer(Envelope event, boolean blocked) {
        records.lock();
        String subject = subject(event);
        String reason = null;
        if (blocked) {
            reason = Fields.text(event.payload(), "reason", 40);
            Fields.require(reason.matches("[a-z][a-z_]{1,39}"));
        }
        if (erasures.erased(subject)) {
            return;
        }
        // Retried until the request is known, for instance while it is being replayed after a restore.
        if (!erasures.requested(subject)) {
            throw new UnknownErasure();
        }
        erasures.answer(subject, event.source(), blocked ? "blocked" : "cleared", reason, event.occurredAt());
        evaluate(subject);
    }

    /** Looks at a pending request again, after anything that may have removed an obstacle. */
    public void reconsider(String subject) {
        if (erasures.requested(subject)) {
            evaluate(subject);
        }
    }

    /** For obstacles that change without an identity event, such as a company membership. */
    public void reconsiderAll() {
        records.lock();
        erasures.pendingSubjects().forEach(this::evaluate);
    }

    private void evaluate(String subject) {
        Set<String> purged = erasures.answered(subject, "erased");
        Set<String> waiting = new TreeSet<>(required);
        waiting.removeAll(purged);
        waiting.removeAll(erasures.answered(subject, "cleared"));
        Set<String> blocked = new TreeSet<>(erasures.answered(subject, "blocked"));
        Set<String> roles = new TreeSet<>(records.activeOperatorDomains(subject));
        holders.forEach(holder -> roles.addAll(holder.domainsHolding(subject)));
        roles.removeAll(purged);
        blocked.addAll(roles);
        waiting.removeAll(blocked);
        if (waiting.isEmpty() && blocked.isEmpty()) {
            execute(subject, erasures.requestedBy(subject));
        } else {
            erasures.state(subject, waiting, blocked);
            projector.erasurePending(subject);
        }
    }

    private void execute(String subject, String requestedBy) {
        erasures.mark(subject, requestedBy);
        erasures.answered(subject, "erased").forEach(domain -> erasures.acknowledge(subject, domain));
        List<String[]> addresses = records.ofSubject(subject, RecordKind.ADDRESS);
        List<String> devices = records.ofSubject(subject, RecordKind.DEVICE).stream()
                .flatMap(d -> records.deviceNeighbours(d[1]).stream()).distinct().toList();
        records.deleteSubject(subject);
        choices.erase(subject);
        addresses.forEach(a -> projector.address(a[0], a[1]));
        devices.forEach(projector::device);
        projector.erased(subject);
        holders.forEach(holder -> holder.forget(subject));
        erasures.close(subject);
        erasures.eraseCopy();
    }

    public void acknowledge(Envelope event) {
        records.lock();
        String subject = subject(event);
        // Retried until the erasure is known, for instance while it is being replayed after a restore.
        if (!erasures.erased(subject)) {
            throw new UnknownErasure();
        }
        erasures.acknowledge(subject, event.source());
    }

    /** An answer about a deletion the platform does not hold. */
    public static final class UnknownErasure extends RuntimeException {
        UnknownErasure() {
            super("unknown_erasure", null, false, false);
        }
    }

    private static String subject(Envelope event) {
        String subject = Fields.text(event.payload(), "subject", 128);
        Fields.require(!event.deleted() && subject.equals(event.aggregateId()));
        return subject;
    }
}
