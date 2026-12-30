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

    private final Erasure erasure;

    public RecordChanges(RecordStore records, ErasureStore erasures, Projector projector, Erasure erasure) {
        this.erasure = erasure;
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
            account(previous);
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

    /** Every kind of record can create or end a domain's relationship with a person, so the account follows. */
    private void republish(RecordKind kind, String source, String id, String subject, Set<String> devices) {
        if (kind == RecordKind.DEVICE) {
            devices.forEach(projector::device);
        } else if (kind == RecordKind.ADDRESS) {
            projector.address(source, id);
        }
        if (subject != null) {
            account(subject);
        }
    }

    private void account(String subject) {
        projector.account(subject);
        erasure.reconsider(subject);
    }
}
