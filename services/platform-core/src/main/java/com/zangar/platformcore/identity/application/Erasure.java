package com.zangar.platformcore.identity.application;

import com.zangar.globaldata.Envelope;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.identity.domain.RecordKind;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import java.util.List;

/**
 * Account deletion on the platform: every table, every published aggregate and the staging copy, in one transaction.
 * The tombstones carry it to the domains' projections, and each domain confirms its own purge.
 */
public class Erasure {
    private final RecordStore records;
    private final ChoiceStore choices;
    private final ErasureStore erasures;
    private final Projector projector;

    public Erasure(RecordStore records, ChoiceStore choices, ErasureStore erasures, Projector projector) {
        this.records = records;
        this.choices = choices;
        this.erasures = erasures;
        this.projector = projector;
    }

    /** Safe to repeat: a second request finds nothing left. The sending domain has purged, so it is acknowledged. */
    public void erase(Envelope event) {
        records.lock();
        String subject = subject(event);
        erasures.mark(subject, event.source());
        erasures.acknowledge(subject, event.source());
        List<String[]> addresses = records.ofSubject(subject, RecordKind.ADDRESS);
        List<String> devices = records.ofSubject(subject, RecordKind.DEVICE).stream()
                .flatMap(d -> records.deviceNeighbours(d[1]).stream()).distinct().toList();
        records.deleteSubject(subject);
        choices.erase(subject);
        addresses.forEach(a -> projector.address(a[0], a[1]));
        devices.forEach(projector::device);
        projector.erased(subject);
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

    /** An acknowledgement of an erasure the platform does not hold. */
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
