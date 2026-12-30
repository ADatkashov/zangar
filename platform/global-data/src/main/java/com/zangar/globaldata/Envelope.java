package com.zangar.globaldata;

import java.time.Instant;
import java.util.Objects;
import java.util.UUID;
import java.util.regex.Pattern;
import tools.jackson.databind.JsonNode;

/**
 * One change of one aggregate. {@code schemaVersion} is the version of the payload contract of {@code type};
 * {@code version} orders changes of the same aggregate. A tombstone has {@code deleted} and an empty payload.
 */
public record Envelope(UUID eventId, String source, String type, int schemaVersion, String aggregateType,
        String aggregateId, long version, Instant occurredAt, UUID cityId, boolean deleted, JsonNode payload) {

    public static final int MAX_PAYLOAD_CHARS = 64 * 1024;
    private static final Pattern NAME = Pattern.compile("[a-z][a-z0-9_-]{0,39}");
    private static final Pattern TYPE = Pattern.compile("[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*){1,4}");

    public Envelope {
        Objects.requireNonNull(eventId, "eventId");
        Objects.requireNonNull(occurredAt, "occurredAt");
        require(source != null && NAME.matcher(source).matches(), "source");
        require(type != null && type.length() <= 100 && TYPE.matcher(type).matches(), "type");
        require(aggregateType != null && NAME.matcher(aggregateType).matches(), "aggregateType");
        require(aggregateId != null && !aggregateId.isBlank() && aggregateId.length() <= 200, "aggregateId");
        require(schemaVersion >= 1, "schemaVersion");
        require(version >= 1, "version");
        require(payload != null && payload.isObject() && payload.toString().length() <= MAX_PAYLOAD_CHARS,
                "payload");
        require(!deleted || payload.isEmpty(), "tombstone payload");
    }

    private static void require(boolean valid, String field) {
        if (!valid) {
            // The field name only: values may be personal data.
            throw new IllegalArgumentException("invalid envelope field: " + field);
        }
    }

    /** Identifiers only, so that an envelope can never put personal data in a log. */
    @Override
    public String toString() {
        return "Envelope[" + source + " " + type + " " + eventId + " v" + version + "]";
    }
}
