package com.zangar.platformcore.trust.application;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.platformcore.trust.infrastructure.AuditRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import tools.jackson.databind.JsonNode;

/**
 * What the platform keeps of a domain's event. Only the listed fields are read and each must have its expected shape:
 * a required one that does not is refused, an optional one is dropped. Both types are facts, so they give the same
 * audit in any order of arrival.
 */
final class AuditIngest {
    private static final Pattern SUBJECT = Pattern.compile("[A-Za-z0-9_.:-]{1,128}");
    private static final Pattern CODE = Pattern.compile("[a-z_]{1,40}");
    private static final Pattern REASON = Pattern.compile("[a-z0-9_]{1,64}");
    private static final Pattern ACTION = Pattern.compile("[A-Za-z0-9_.{}*/ :-]{1,160}");
    private static final Pattern SHARD = Pattern.compile("[a-z0-9_-]{0,40}");
    private static final Pattern CORRELATION = Pattern.compile("[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}");
    private static final Set<String> ROLES = Set.of("consumer", "business", "pro", "control", "system", "unknown");
    private static final Set<String> RESULTS = Set.of("SUCCESS", "DENIED");
    private static final Set<String> SEVERITIES = Set.of("INFO", "LOW", "MEDIUM", "HIGH");

    private final AuditRepository audit;

    AuditIngest(AuditRepository audit) {
        this.audit = audit;
    }

    void record(Envelope event) {
        JsonNode in = event.payload();
        String actor = required(in, "actor", SUBJECT);
        String resourceId = optional(in, "resourceId", SUBJECT);
        // Sorted, so that two arrivals naming the same two subjects cannot block each other.
        Stream.of(actor, resourceId).filter(s -> s != null).map(AuditIngest::hash).sorted().distinct()
                .forEach(audit::lockSubject);
        audit.append(new AuditRecord(null, event.source(), shard(in), event.aggregateId(), required(in, "type", CODE),
                event.occurredAt(), null, current(actor), oneOf(in, "actorRole", ROLES),
                required(in, "action", ACTION), optional(in, "resourceType", CODE),
                resourceId == null ? null : current(resourceId), event.cityId(),
                optional(in, "correlationId", CORRELATION), oneOf(in, "result", RESULTS),
                optional(in, "reasonCode", REASON), oneOf(in, "severity", SEVERITIES)));
    }

    void erase(Envelope event) {
        String subject = required(event.payload(), "subject", SUBJECT);
        String hash = hash(subject);
        audit.lockSubject(hash);
        audit.erase(hash, subject, "erased:" + UUID.randomUUID());
    }

    private String current(String subject) {
        String pseudonym = audit.pseudonymOf(hash(subject));
        return pseudonym == null ? subject : pseudonym;
    }

    private static String shard(JsonNode in) {
        String shard = in.path("shard").asString("");
        if (!SHARD.matcher(shard).matches()) {
            throw invalid();
        }
        return shard;
    }

    private static String optional(JsonNode in, String field, Pattern shape) {
        JsonNode value = in.path(field);
        return value.isString() && shape.matcher(value.asString()).matches() ? value.asString() : null;
    }

    private static String required(JsonNode in, String field, Pattern shape) {
        String value = optional(in, field, shape);
        if (value == null) {
            throw invalid();
        }
        return value;
    }

    private static String oneOf(JsonNode in, String field, Set<String> allowed) {
        String value = in.path(field).asString("");
        if (!allowed.contains(value)) {
            throw invalid();
        }
        return value;
    }

    private static InboundHandler.Rejected invalid() {
        return new InboundHandler.Rejected("invalid_payload", false);
    }

    static String hash(String subject) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(subject.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
