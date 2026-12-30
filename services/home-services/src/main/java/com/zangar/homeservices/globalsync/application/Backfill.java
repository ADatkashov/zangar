package com.zangar.homeservices.globalsync.application;

import com.zangar.homeservices.globalsync.infrastructure.BackfillStore;
import com.zangar.homeservices.globalsync.infrastructure.LocalRecords;
import com.zangar.homeservices.globalsync.infrastructure.PlatformReconciliation;
import com.zangar.homeservices.shared.GlobalSwitches;
import com.zangar.homeservices.shared.GlobalSync.Record;
import com.zangar.homeservices.shared.Shards;
import io.micrometer.core.instrument.MeterRegistry;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.node.ObjectNode;

/**
 * Sends what existed before the switch was turned on, page by page and resuming after a restart, and then compares
 * with the platform at an interval and sends again what differs: what could not be queued, or changed while the switch
 * was off. Runs on the primary shard, which owns people and companies. Both may run twice without harm.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class Backfill {
    private static final Logger log = LoggerFactory.getLogger(Backfill.class);
    private static final List<String> IDENTITY = List.of(Record.PROFILE.name(), Record.ADDRESS.name(),
            Record.OPERATOR.name(), Record.DEVICE.name(), Record.DELIVERY_PREF.name(), "CONSENT", "PREFERENCE");

    private final ChannelSync channel;
    private final LocalRecords records;
    private final PlatformReconciliation platform;
    private final GlobalSwitches switches;
    private final Shards shards;
    private final BackfillStore store;
    private final TransactionTemplate transaction;
    private final MeterRegistry meters;
    private final Duration interval;
    private final int pageSize;

    Backfill(ChannelSync channel, LocalRecords records, PlatformReconciliation platform, GlobalSwitches switches,
            Shards shards, BackfillStore store, PlatformTransactionManager transactions, MeterRegistry meters,
            @Value("${zangar.global.reconcile-interval:PT1H}") Duration interval,
            @Value("${zangar.global.backfill-page:200}") int pageSize) {
        this.channel = channel;
        this.records = records;
        this.platform = platform;
        this.switches = switches;
        this.shards = shards;
        this.store = store;
        this.transaction = new TransactionTemplate(transactions);
        this.meters = meters;
        this.interval = interval;
        this.pageSize = Math.clamp(pageSize, 1, 500);
    }

    @Scheduled(initialDelayString = "${zangar.global.backfill-interval:PT30S}",
            fixedDelayString = "${zangar.global.backfill-interval:PT30S}")
    void scheduled() {
        run();
    }

    public synchronized void run() {
        shards.onPrimary(() -> {
            for (String kind : kinds()) {
                try {
                    while (step(kind)) {
                        // one page per transaction
                    }
                    if (store.due(kind, interval)) {
                        reconcile(kind);
                    }
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    return null;
                } catch (Exception e) {
                    meters.counter("zangar.global.backfill.failed", "kind", kind).increment();
                    log.warn("backfill or reconciliation not finished, will retry: {} {}", kind,
                            e.getClass().getSimpleName());
                }
            }
            return null;
        });
    }

    private List<String> kinds() {
        List<String> kinds = new ArrayList<>();
        if (switches.identity()) {
            kinds.addAll(IDENTITY);
        }
        if (switches.companies()) {
            kinds.add(Record.COMPANY.name());
        }
        if (switches.cities()) {
            kinds.add("CITY");
        }
        return kinds;
    }

    /** One page of the backfill; false when there is nothing left of it. */
    boolean step(String kind) {
        if ("CITY".equals(kind)) {
            return false;
        }
        return Boolean.TRUE.equals(transaction.execute(t -> {
            Optional<String> after = store.resume(kind);
            if (after.isEmpty()) {
                return false;
            }
            List<String> ids = ids(kind, after.get(), pageSize);
            ids.forEach(id -> send(kind, id));
            boolean done = ids.size() < pageSize;
            store.advance(kind, ids.isEmpty() ? after.get() : ids.getLast(), ids.size(), done);
            return !done;
        }));
    }

    private List<String> ids(String kind, String after, int limit) {
        return switch (kind) {
            case "CONSENT" -> records.consentSubjects(after, limit);
            case "PREFERENCE" -> records.preferenceSubjects(after, limit);
            default -> records.ids(Record.valueOf(kind), after, limit);
        };
    }

    private void send(String kind, String id) {
        switch (kind) {
            case "CONSENT" -> consents(id).forEach(channel::publishConsent);
            case "PREFERENCE" -> records.preferences(id).forEach(channel::publishPreference);
            default -> channel.publish(Record.valueOf(kind), id);
        }
    }

    private List<LocalRecords.Choice> consents(String subject) {
        return records.consents(subject, channel.subjectHash(subject));
    }

    private static final class Result {
        private long local;
        private long missing;
        private long different;
        private long extra;
        private long erased;
        private final MessageDigest checksum = sha256();
    }

    /** Compares one kind with the platform, sends again what differs and records counts and a checksum. */
    public void reconcile(String kind) throws Exception {
        Result result = new Result();
        switch (kind) {
            case "CONSENT", "PREFERENCE" -> choices(kind, result);
            case "COMPANY" -> companies(result);
            case "CITY" -> cities(result);
            default -> records(Record.valueOf(kind), result);
        }
        store.compared(kind, new BackfillStore.Comparison(result.local,
                HexFormat.of().formatHex(result.checksum.digest()), result.missing, result.different, result.extra,
                result.erased));
        log.info("reconciliation {}: local={} missing={} different={} extra={} erased={}", kind, result.local,
                result.missing, result.different, result.extra, result.erased);
    }

    private void records(Record record, Result result) throws Exception {
        String after = "";
        boolean last = false;
        while (!last) {
            List<String> ids = records.ids(record, after, pageSize);
            last = ids.size() < pageSize;
            List<PlatformReconciliation.Entry> entries = new ArrayList<>();
            for (String id : ids) {
                Optional<ObjectNode> state = records.read(record, id);
                state.ifPresent(payload -> {
                    entries.add(new PlatformReconciliation.Entry(id, payload));
                    result.local++;
                    result.checksum.update((id + "\n" + payload + "\n").getBytes(StandardCharsets.UTF_8));
                });
            }
            if (!last && entries.isEmpty()) {
                after = ids.getLast();
                continue;
            }
            var diff = platform.records(record.name(), after, last, entries);
            result.missing += diff.missing().size();
            result.different += diff.different().size();
            result.extra += diff.extra().size();
            result.erased += diff.erased().size();
            Set<String> stale = new LinkedHashSet<>(diff.missing());
            stale.addAll(diff.different());
            stale.addAll(diff.extra());
            // A removal is read as such and sent as a tombstone. People the platform erased are not sent again.
            stale.forEach(id -> transaction.executeWithoutResult(t -> channel.publish(record, id)));
            if (!last) {
                after = entries.getLast().id();
            }
        }
    }

    private void choices(String kind, Result result) throws Exception {
        boolean consent = "CONSENT".equals(kind);
        String after = "";
        while (true) {
            List<String> subjects = ids(kind, after, 100);
            List<LocalRecords.Choice> held = new ArrayList<>();
            for (String subject : subjects) {
                held.addAll(consent ? consents(subject) : records.preferences(subject));
            }
            for (LocalRecords.Choice c : held) {
                result.local++;
                result.checksum.update((c.subject() + "\n" + c.scope() + "\n" + c.name() + "\n" + c.allowed() + "\n")
                        .getBytes(StandardCharsets.UTF_8));
            }
            for (int from = 0; from < held.size(); from += 500) {
                List<LocalRecords.Choice> page = held.subList(from, Math.min(from + 500, held.size()));
                var diff = platform.choices(consent ? "CONSENT" : "NOTIFICATION", page);
                result.missing += diff.unknown().size();
                result.different += diff.stricter().size();
                result.extra += diff.violations().size();
                result.erased += diff.erased().size();
                // What the platform does not know, or allows although it is refused here. What it forbids and this
                // service allows is already enforced by the restriction it publishes.
                Set<Integer> resend = new LinkedHashSet<>(diff.unknown());
                resend.addAll(diff.stricter());
                for (int index : resend) {
                    LocalRecords.Choice choice = page.get(index);
                    transaction.executeWithoutResult(t -> {
                        if (consent) {
                            channel.publishConsent(choice);
                        } else {
                            channel.publishPreference(choice);
                        }
                    });
                }
            }
            if (subjects.size() < 100) {
                return;
            }
            after = subjects.getLast();
        }
    }

    /**
     * The platform has no comparison call for companies: every profile is sent again, which changes nothing when it is
     * already known, and those not yet in the published companies are counted.
     */
    private void companies(Result result) {
        String after = "";
        while (true) {
            List<String> ids = records.ids(Record.COMPANY, after, pageSize);
            for (String id : ids) {
                records.read(Record.COMPANY, id).ifPresent(payload -> {
                    result.local++;
                    result.checksum.update((id + "\n" + payload + "\n").getBytes(StandardCharsets.UTF_8));
                });
                if (!store.companyPublished(id)) {
                    result.missing++;
                }
                transaction.executeWithoutResult(t -> channel.publish(Record.COMPANY, id));
            }
            if (ids.size() < pageSize) {
                return;
            }
            after = ids.getLast();
        }
    }

    /** Cities are only compared: this service is not told to change its own, and the platform is loaded by import. */
    private void cities(Result result) {
        store.cities().forEach(city -> {
            result.local++;
            result.checksum.update((city.content() + "\n").getBytes(StandardCharsets.UTF_8));
            result.missing += city.missing() ? 1 : 0;
            result.different += city.different() ? 1 : 0;
        });
        result.extra = store.unknownCities();
    }

    private static MessageDigest sha256() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
