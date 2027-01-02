package com.zangar.homeservices.trust.application;

import com.zangar.globaldata.producer.Outbox;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.trust.infrastructure.SecurityEventRepository;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/**
 * Queues this service's security facts for the central audit (ADR-025, decision 6), in the transaction that records
 * them locally. The payload carries what the local journal carries: ids and codes.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
class CentralAudit {
    private final Outbox outbox;
    private final Shards shards;
    private final MeterRegistry meters;

    CentralAudit(Outbox outbox, Shards shards, MeterRegistry meters) {
        this.outbox = outbox;
        this.shards = shards;
        this.meters = meters;
    }

    void forward(SecurityEventRepository.Row row, SecurityEventRepository.Stored stored) {
        var event = row.event();
        String shard = shards.several() ? shards.current() : "";
        // The time is part of the key: a database restored from a backup hands the same row ids out again.
        String key = (shard.isEmpty() ? "" : shard + ":") + stored.id() + ":"
                + ChronoUnit.MICROS.between(java.time.Instant.EPOCH, stored.occurredAt());
        ObjectNode payload = JsonNodeFactory.instance.objectNode()
                .put("shard", shard)
                .put("type", event.type().name().toLowerCase(java.util.Locale.ROOT))
                .put("actor", row.actor())
                .put("actorRole", row.role())
                // A path that matched no route is caller text; the platform accepts route characters only.
                .put("action", event.action().replaceAll("[^A-Za-z0-9_.{}*/ :-]", "_"))
                .put("resourceType", event.resourceType())
                .put("resourceId", event.resourceId())
                .put("correlationId", row.correlationId())
                .put("result", event.type().denied() ? "DENIED" : "SUCCESS")
                .put("reasonCode", event.reasonCode())
                .put("severity", event.type().severity());
        outbox.appendFact(new Outbox.Change("trust.security_event.recorded", 1, "security_event", key,
                stored.cityId(), false, payload));
    }

    void subjectErased(String subject) {
        // An event the platform refused is kept for a later requeue: not with this subject in it.
        outbox.redactDeadLetters("actor", subject, "erased:local");
        outbox.redactDeadLetters("resourceId", subject, "erased:local");
        outbox.appendFact(Outbox.Change.of("trust.subject.erased", "subject", UUID.randomUUID().toString(),
                JsonNodeFactory.instance.objectNode().put("subject", subject)));
    }

    void notForwarded() {
        meters.counter("zangar.trust.forward.failed").increment();
    }
}
