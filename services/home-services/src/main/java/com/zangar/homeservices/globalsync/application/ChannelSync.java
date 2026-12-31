package com.zangar.homeservices.globalsync.application;

import com.zangar.globaldata.producer.Outbox;
import com.zangar.homeservices.globalsync.infrastructure.ChannelStore;
import com.zangar.homeservices.globalsync.infrastructure.LocalRecords;
import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.shared.GlobalSwitches;
import com.zangar.homeservices.shared.GlobalSync;
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Instant;
import java.util.Locale;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/**
 * Queues this service's changes for platform-core in the transaction of the change itself. A report is written in a
 * savepoint of its own: when it fails, the change stays and the next reconciliation sends it again.
 */
@Component
public class ChannelSync implements GlobalSync {
    private static final Logger log = LoggerFactory.getLogger(ChannelSync.class);

    private final ObjectProvider<Outbox> outbox;
    private final LocalRecords records;
    private final MarketingEventService hashes;
    private final GlobalSwitches switches;
    private final ChannelStore store;
    private final TransactionTemplate savepoint;
    private final Counter failed;

    ChannelSync(ObjectProvider<Outbox> outbox, LocalRecords records, MarketingEventService hashes,
            GlobalSwitches switches, ChannelStore store, PlatformTransactionManager transactions, MeterRegistry meters) {
        this.outbox = outbox;
        this.records = records;
        this.hashes = hashes;
        this.switches = switches;
        this.store = store;
        this.savepoint = new TransactionTemplate(transactions);
        this.savepoint.setPropagationBehavior(TransactionDefinition.PROPAGATION_NESTED);
        this.failed = meters.counter("zangar.global.forward.failed", "stream", "records");
    }

    @Override
    public void changed(Record record, Object id) {
        if (record == Record.COMPANY ? switches.companies() : switches.identity()) {
            guarded(record.name(), () -> publish(record, String.valueOf(id)));
        }
    }

    @Override
    public void consent(String subject, String audience, String channel, boolean allowed) {
        if (switches.identity()) {
            guarded("CONSENT", () -> publishConsent(
                    new LocalRecords.Choice(subject, audience, channel, allowed,
                            java.time.OffsetDateTime.now(java.time.ZoneOffset.UTC))));
        }
    }

    @Override
    public void preference(String subject, String app, String setting, boolean allowed) {
        if (switches.identity()) {
            guarded("PREFERENCE", () -> publishPreference(
                    new LocalRecords.Choice(subject, app, setting, allowed,
                            java.time.OffsetDateTime.now(java.time.ZoneOffset.UTC))));
        }
    }

    @Override
    public boolean signInWaits() {
        return switches.identity();
    }

    @Override
    public void accountPurged(String subject) {
        if (!switches.identity()) {
            return;
        }
        store.purgedHere(subject);
        erased(subject);
    }

    /** "Purged here, delete everywhere". Needs a transaction. */
    void erased(String subject) {
        fact("identity.account.erased", subject, JsonNodeFactory.instance.objectNode().put("subject", subject));
    }

    @Override
    public void personPurged(String subject) {
        store.dropRestrictions(subject);
        if (!switches.identity()) {
            return;
        }
        store.dropQueued(subject);
    }

    /** An answer about a deletion; {@code reason} only for a refusal. Needs a transaction. */
    void answer(String subject, String answer, String reason) {
        ObjectNode payload = JsonNodeFactory.instance.objectNode().put("subject", subject);
        if (reason != null) {
            payload.put("reason", reason);
        }
        fact("identity.erasure." + answer, subject, payload);
    }

    /** Queues the record as it is now, or its removal. Needs a transaction; a failure is the caller's. */
    void publish(Record record, String id) {
        records.lock(record, id);
        Optional<ObjectNode> state = records.read(record, id);
        String aggregate = record == Record.COMPANY ? "company_profile" : record.name().toLowerCase(Locale.ROOT);
        String type = record == Record.COMPANY ? "companies.profile.changed" : "identity." + aggregate + ".state";
        if (state.isPresent()) {
            outbox().append(Outbox.Change.of(type, aggregate, id, state.get()));
        } else if (record != Record.COMPANY) {
            // A company is never removed by this service: a tombstone would erase its profile for good.
            outbox().append(Outbox.Change.tombstone(type, aggregate, id));
        }
    }

    void publishConsent(LocalRecords.Choice choice) {
        ObjectNode payload = JsonNodeFactory.instance.objectNode().put("subject", choice.subject())
                .put("audience", choice.scope()).put("channel", choice.name()).put("allowed", choice.allowed());
        fact("identity.consent.recorded", choice.subject(), stamp(payload, choice));
    }

    void publishPreference(LocalRecords.Choice choice) {
        ObjectNode payload = JsonNodeFactory.instance.objectNode().put("subject", choice.subject())
                .put("app", choice.scope()).put("setting", choice.name()).put("allowed", choice.allowed());
        fact("identity.preference.recorded", choice.subject(), stamp(payload, choice));
    }

    String subjectHash(String subject) {
        return hashes.hash(subject);
    }

    private static ObjectNode stamp(ObjectNode payload, LocalRecords.Choice choice) {
        if (choice.actAt() != null) {
            Instant at = choice.actAt().toInstant();
            payload.put("actAt", at.toString());
        }
        return payload;
    }

    private void fact(String type, String subject, ObjectNode payload) {
        String aggregate = type.startsWith("identity.consent") ? "consent"
                : type.startsWith("identity.preference") ? "preference" : "account";
        outbox().appendFact(Outbox.Change.of(type, aggregate, subject, payload));
    }

    private Outbox outbox() {
        return outbox.getObject();
    }

    private void guarded(String kind, Runnable work) {
        try {
            savepoint.executeWithoutResult(t -> work.run());
        } catch (RuntimeException e) {
            failed.increment();
            // The kind and the failure's class only: ids and values are personal data.
            log.warn("change not queued for the platform: {} {}", kind, e.getClass().getSimpleName());
        }
    }
}
