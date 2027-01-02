package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.GlobalRows;
import com.zangar.beauty.global.infrastructure.GlobalViews;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.GlobalSwitches;
import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.producer.Outbox;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/** Queues this service's changes in the outbox of the transaction that made them. */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
class GlobalPublisher implements GlobalEvents {
    private static final Logger log = LoggerFactory.getLogger(GlobalPublisher.class);

    private final Outbox outbox;
    private final GlobalRows rows;
    private final GlobalViews views;
    private final Shards shards;
    private final GlobalSwitches switches;
    private final MeterRegistry meters;
    private final TransactionTemplate savepoint;

    GlobalPublisher(Outbox outbox, GlobalRows rows, GlobalViews views, Shards shards, GlobalSwitches switches,
                    MeterRegistry meters, PlatformTransactionManager transactions) {
        this.outbox = outbox;
        this.rows = rows;
        this.views = views;
        this.shards = shards;
        this.switches = switches;
        this.meters = meters;
        this.savepoint = new TransactionTemplate(transactions);
        this.savepoint.setPropagationBehavior(TransactionDefinition.PROPAGATION_NESTED);
    }

    @Override
    public void operatorChanged(String subject) {
        if (!switches.identity()) {
            return;
        }
        outbox.append(rows.operator(subject)
                .map(row -> Outbox.Change.of("identity.operator.state", "operator", subject,
                        GlobalPayloads.operator(row)))
                .orElseGet(() -> Outbox.Change.tombstone("identity.operator.state", "operator", subject)));
    }

    @Override
    public void deviceChanged(String app, UUID installationId) {
        if (!switches.identity()) {
            // A registration made now still replaces a suppression received while the switch was on.
            if (rows.device(app, installationId).isPresent()) {
                views.deviceRegistered(app, installationId);
            }
            return;
        }
        String key = GlobalPayloads.deviceKey(app, installationId);
        var row = rows.device(app, installationId);
        outbox.append(row.map(d -> Outbox.Change.of("identity.device.state", "device", key, GlobalPayloads.device(d)))
                .orElseGet(() -> Outbox.Change.tombstone("identity.device.state", "device", key)));
        if (row.isPresent()) {
            views.deviceRegistered(app, installationId);
        }
    }

    @Override
    public void preferenceChanged(String subject, String app) {
        if (!switches.identity()) {
            return;
        }
        rows.preference(subject, app).ifPresent(row -> outbox.appendFact(GlobalPayloads.preference(row)));
    }

    @Override
    public void partnerChanged(UUID partnerId) {
        if (!switches.companies()) {
            return;
        }
        rows.partner(partnerId).ifPresent(row -> outbox.append(GlobalPayloads.partner(row)));
    }

    @Override
    public void controlAction(long auditId, Instant at, String actor, String action, String targetType,
                              String targetId) {
        String shard = shards.several() ? shards.current() : "";
        // The time is part of the key: a database restored from a backup hands the same row ids out again.
        String key = (shard.isEmpty() ? "" : shard + ":") + auditId + ":" + ChronoUnit.MICROS.between(Instant.EPOCH, at);
        ObjectNode payload = JsonNodeFactory.instance.objectNode()
                .put("shard", shard)
                .put("type", "control_action")
                .put("actor", actor)
                .put("actorRole", "control")
                .put("action", action)
                .put("resourceType", targetType)
                .put("resourceId", targetId)
                .put("correlationId", MDC.get("correlationId"))
                .put("result", "SUCCESS")
                .put("severity", action.startsWith("operator.") ? "MEDIUM" : "INFO");
        try {
            savepoint.executeWithoutResult(tx -> outbox.appendFact(
                    Outbox.Change.of("trust.security_event.recorded", "security_event", key, payload)));
        } catch (RuntimeException e) {
            meters.counter("zangar.global.forward.failed").increment();
            log.warn("control action not queued for the central audit: {}", e.getClass().getSimpleName());
        }
    }
}
