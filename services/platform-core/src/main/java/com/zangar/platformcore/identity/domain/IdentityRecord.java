package com.zangar.platformcore.identity.domain;

import java.time.Instant;
import tools.jackson.databind.node.ObjectNode;

/** One domain's record in canonical form: only the known fields, with normalised times. */
public record IdentityRecord(RecordKind kind, String id, String subject, ObjectNode payload, Instant changedAt) {
    /** Identifiers and personal fields stay out of logs. */
    @Override
    public String toString() {
        return "IdentityRecord[" + kind + "]";
    }
}
