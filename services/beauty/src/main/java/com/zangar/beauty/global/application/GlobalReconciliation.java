package com.zangar.beauty.global.application;

import com.zangar.beauty.global.domain.ReconciliationApi;
import com.zangar.beauty.global.infrastructure.GlobalRows;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.GlobalSwitches;
import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.ChangeFeed;
import io.micrometer.core.instrument.MeterRegistry;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.BiFunction;
import java.util.function.Consumer;
import java.util.function.Function;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Compares what this service holds with what platform-core holds for it, and repairs by sending rows again. Runs after
 * the backfill has finished. Only counts, a checksum and reason codes are logged, never an identifier.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalReconciliation {
    private static final Logger log = LoggerFactory.getLogger(GlobalReconciliation.class);

    /** {@code checksum}: SHA-256 of the local ids in order. {@code platformOnly} also counts what was not repaired. */
    public record Report(String kind, long local, String checksum, int missing, int different, int platformOnly,
                         int erased) {
        public boolean matches() {
            return missing == 0 && different == 0 && platformOnly == 0 && erased == 0;
        }
    }

    private final GlobalRows rows;
    private final GlobalEvents events;
    private final ReconciliationApi platform;
    private final ChangeFeed.Source feed;
    private final GlobalBackfill backfill;
    private final GlobalSync sync;
    private final Shards shards;
    private final TransactionTemplate transaction;
    private final MeterRegistry meters;
    private final GlobalSwitches switches;
    private final Map<String, AtomicLong> differences = new ConcurrentHashMap<>();

    GlobalReconciliation(GlobalRows rows, GlobalEvents events, ReconciliationApi platform, ChangeFeed.Source feed,
                         GlobalBackfill backfill, GlobalSync sync, Shards shards,
                         PlatformTransactionManager transactions, MeterRegistry meters,
                         GlobalSwitches switches) {
        this.rows = rows;
        this.events = events;
        this.platform = platform;
        this.feed = feed;
        this.backfill = backfill;
        this.sync = sync;
        this.shards = shards;
        this.transaction = new TransactionTemplate(transactions);
        this.meters = meters;
        this.switches = switches;
    }

    @Scheduled(initialDelayString = "${zangar.global.reconcile-interval}",
            fixedDelayString = "${zangar.global.reconcile-interval}")
    void sweep() {
        if (backfill.complete()) {
            run();
        }
    }

    /** One pass over every kind; a kind the platform cannot compare now is skipped. */
    public List<Report> run() {
        List<Report> reports = new ArrayList<>();
        List<java.util.function.Supplier<Report>> kinds = new ArrayList<>();
        if (switches.identity()) {
            kinds.addAll(List.of(this::operators, this::devices, this::preferences));
        }
        if (switches.companies()) {
            kinds.add(this::partners);
        }
        for (var kind : kinds) {
            try {
                Report report = kind.get();
                reports.add(report);
                differences.computeIfAbsent(report.kind(), k -> meters.gauge("zangar.global.reconciliation.differences",
                        List.of(io.micrometer.core.instrument.Tag.of("kind", k)), new AtomicLong()))
                        .set(report.missing() + report.different() + report.platformOnly() + report.erased());
                log.info("reconciliation {}", report);
            } catch (RuntimeException e) {
                log.warn("reconciliation not done: {}", e.getClass().getSimpleName());
            }
        }
        return reports;
    }

    private Report operators() {
        return records("OPERATOR", (after, limit) -> rows.operatorsAfter(after, limit).stream()
                        .map(o -> new ReconciliationApi.Entry(o.subject(), GlobalPayloads.operator(o))).toList(),
                events::operatorChanged, id -> id);
    }

    private Report devices() {
        return records("DEVICE", (after, limit) -> rows.devicesAfter(after, limit).stream()
                        .map(d -> new ReconciliationApi.Entry(GlobalPayloads.deviceKey(d.app(), d.installationId()),
                                GlobalPayloads.device(d))).toList(),
                id -> withDevice(id, events::deviceChanged),
                id -> device(id, (app, installation) -> rows.device(app, installation)
                        .map(GlobalRows.Device::subject).orElse(null)));
    }

    private static <T> T device(String key, BiFunction<String, UUID, T> work) {
        int colon = key.indexOf(':');
        return work.apply(key.substring(0, colon), UUID.fromString(key.substring(colon + 1)));
    }

    private static void withDevice(String key, java.util.function.BiConsumer<String, UUID> work) {
        int colon = key.indexOf(':');
        work.accept(key.substring(0, colon), UUID.fromString(key.substring(colon + 1)));
    }

    private Report records(String kind, BiFunction<String, Integer, List<ReconciliationApi.Entry>> page,
                           Consumer<String> resend, Function<String, String> subjectOf) {
        return shards.onPrimary(() -> {
            MessageDigest digest = sha256();
            long local = 0;
            int missing = 0;
            int different = 0;
            int platformOnly = 0;
            int erased = 0;
            String after = "";
            boolean last = false;
            while (!last) {
                String from = after;
                List<ReconciliationApi.Entry> entries = page.apply(from, ReconciliationApi.MAX_PAGE);
                last = entries.size() < ReconciliationApi.MAX_PAGE;
                entries.forEach(e -> update(digest, e.id()));
                local += entries.size();
                var diff = platform.records(new ReconciliationApi.RecordPage(kind, from, last, entries));
                missing += diff.missing().size();
                different += diff.different().size();
                platformOnly += diff.extra().size();
                erased += diff.erased().size();
                // Reads the row again: a row that is gone is reported as removed.
                diff.missing().forEach(id -> inTransaction(() -> resend.accept(id)));
                diff.different().forEach(id -> inTransaction(() -> resend.accept(id)));
                // Twice: a registration committed while the first removal was queued is then reported after it.
                diff.extra().forEach(id -> inTransaction(() -> {
                    resend.accept(id);
                    resend.accept(id);
                }));
                diff.erased().forEach(id -> inTransaction(() -> {
                    String subject = subjectOf.apply(id);
                    if (subject != null) {
                        rows.mustErase(subject);
                    }
                }));
                after = entries.isEmpty() ? from : entries.getLast().id();
            }
            return new Report(kind, local, HexFormat.of().formatHex(digest.digest()), missing, different,
                    platformOnly, erased);
        });
    }

    private Report preferences() {
        return shards.onPrimary(() -> {
            MessageDigest digest = sha256();
            long local = 0;
            int violations = 0;
            int unknown = 0;
            int stricter = 0;
            int erased = 0;
            String after = "";
            boolean last = false;
            while (!last) {
                List<GlobalRows.Preference> page = rows.preferencesAfter(after, ReconciliationApi.MAX_PAGE);
                last = page.size() < ReconciliationApi.MAX_PAGE;
                if (page.isEmpty()) {
                    break;
                }
                local += page.size();
                page.forEach(p -> update(digest, p.subject() + ":" + p.app()));
                var diff = platform.choices(page.stream().map(p -> new ReconciliationApi.Held("NOTIFICATION",
                        p.subject(), p.app(), "push", p.pushEnabled())).toList());
                violations += diff.violations().size();
                unknown += diff.unknown().size();
                stricter += diff.stricter().size();
                erased += diff.erased().size();
                for (int position : concat(diff.unknown(), diff.stricter())) {
                    var p = page.get(position);
                    inTransaction(() -> events.preferenceChanged(p.subject(), p.app()));
                }
                diff.erased().forEach(position -> inTransaction(() -> rows.mustErase(page.get(position).subject())));
                after = page.getLast().subject() + ":" + page.getLast().app();
            }
            if (violations > 0) {
                // The platform forbids what this service allows: the restrictions are read again.
                sync.resync(com.zangar.beauty.global.infrastructure.IdentityProjection.STREAM);
            }
            return new Report("PREFERENCE", local, HexFormat.of().formatHex(digest.digest()), unknown,
                    violations + stricter, 0, erased);
        });
    }

    /** Salon profiles, by id, against the companies stream. A profile only the platform has is reported, not removed. */
    private Report partners() {
        Set<String> local = new TreeSet<>();
        shards.each(() -> rows.partnerIds(shards.elsewhere())).forEach(local::addAll);
        Set<String> remote = new TreeSet<>();
        try {
            long after = 0;
            while (true) {
                ChangeFeed.Page page = feed.read("companies", after, 200, true);
                if (page.changes().isEmpty()) {
                    break;
                }
                for (ChangeFeed.Change change : page.changes()) {
                    change.event().payload().path("profiles").forEach(profile -> {
                        if (profile.path("domain").asString("").equals("beauty")) {
                            remote.add(profile.path("profileId").asString(""));
                        }
                    });
                    after = change.position();
                }
            }
        } catch (Exception e) {
            if (e instanceof InterruptedException) {
                Thread.currentThread().interrupt();
            }
            throw new IllegalStateException("companies stream not read: " + e.getClass().getSimpleName());
        }
        MessageDigest digest = sha256();
        local.forEach(id -> update(digest, id));
        List<String> missing = local.stream().filter(id -> !remote.contains(id)).toList();
        missing.forEach(id -> {
            UUID salon = UUID.fromString(id);
            shards.owner("SELECT city_id FROM partner WHERE id = ?", () -> {
                inTransaction(() -> events.partnerChanged(salon));
                return null;
            }, salon);
        });
        int platformOnly = (int) remote.stream().filter(id -> !local.contains(id)).count();
        return new Report("PARTNER", local.size(), HexFormat.of().formatHex(digest.digest()), missing.size(), 0,
                platformOnly, 0);
    }

    private void inTransaction(Runnable work) {
        transaction.executeWithoutResult(tx -> work.run());
    }

    private static List<Integer> concat(List<Integer> first, List<Integer> second) {
        List<Integer> all = new ArrayList<>(first);
        all.addAll(second);
        return all;
    }

    private static void update(MessageDigest digest, String id) {
        digest.update(id.getBytes(StandardCharsets.UTF_8));
        digest.update((byte) '\n');
    }

    private static MessageDigest sha256() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
