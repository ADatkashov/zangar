package com.zangar.platformcore.identity.application;

import com.zangar.globaldata.Envelope;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.identity.domain.IdentityRecord;
import com.zangar.platformcore.identity.domain.RecordKind;
import com.zangar.platformcore.identity.domain.RecordParser;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import java.util.LinkedHashSet;
import java.util.Set;

/** Applies the state of one domain record, inside the inbox transaction. */
public class RecordChanges {
    private final RecordStore records;
    private final ErasureStore erasures;
    private final Projector projector;

    public RecordChanges(RecordStore records, ErasureStore erasures, Projector projector) {
        this.records = records;
        this.erasures = erasures;
        this.projector = projector;
    }

    public void apply(RecordKind kind, Envelope event) {
        records.lock();
        if (event.deleted()) {
            remove(kind, event);
            return;
        }
        IdentityRecord record = RecordParser.parse(kind, event.aggregateId(), event.payload(), event.occurredAt());
        // Accepted and discarded: a refusal would keep the personal data waiting in the sender's dead letters.
        if (erasures.erased(record.subject())) {
            return;
        }
        Set<String> devices = devicesAffected(kind, record.id());
        String previous = records.subjectOf(event.source(), kind, record.id()).orElse(null);
        records.save(event.source(), record);
        devices.addAll(devicesAffected(kind, record.id()));
        republish(kind, event.source(), record.id(), record.subject(), devices);
        if (previous != null && !previous.equals(record.subject())) {
            republishAccount(kind, previous);
        }
    }

    private void remove(RecordKind kind, Envelope event) {
        String id = event.aggregateId();
        Fields.require(kind != RecordKind.DEVICE || RecordParser.isDeviceId(id));
        String subject = records.subjectOf(event.source(), kind, id).orElse(null);
        Set<String> devices = devicesAffected(kind, id);
        records.remove(event.source(), kind, id, event.occurredAt());
        republish(kind, event.source(), id, subject, devices);
    }

    private Set<String> devicesAffected(RecordKind kind, String id) {
        return kind == RecordKind.DEVICE ? new LinkedHashSet<>(records.deviceNeighbours(id)) : new LinkedHashSet<>();
    }

    private void republish(RecordKind kind, String source, String id, String subject, Set<String> devices) {
        switch (kind) {
            case DEVICE -> devices.forEach(projector::device);
            case ADDRESS -> projector.address(source, id);
            default -> {
                if (subject != null) {
                    projector.account(subject);
                }
            }
        }
    }

    private void republishAccount(RecordKind kind, String subject) {
        if (kind != RecordKind.DEVICE && kind != RecordKind.ADDRESS) {
            projector.account(subject);
        }
    }
}
