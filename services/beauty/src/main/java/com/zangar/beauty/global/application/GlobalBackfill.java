package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.GlobalRows;
import com.zangar.beauty.shared.GlobalSwitches;
import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.producer.Outbox;
import java.util.List;
import java.util.function.BiFunction;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Sends the current state of everything this service reports, one page per transaction. The page's rows, their events
 * and the position commit together, so a crash resumes where it stopped; sending a row again changes nothing on the
 * platform. A higher {@code backfill-generation} sends everything again (resynchronisation).
 */
@Component
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalBackfill {
    private static final Logger log = LoggerFactory.getLogger(GlobalBackfill.class);
    /** Held on the primary only; salons live on every shard. */
    private static final List<String> GLOBAL_KINDS = List.of("operator", "device", "preference");
    private static final String PARTNER = "partner";
    private static final int PAGES_PER_ROUND = 5;

    private record Page(int size, String last) { }

    private final GlobalRows rows;
    private final Outbox outbox;
    private final Shards shards;
    private final TransactionTemplate transaction;
    private final int generation;
    private final GlobalSwitches switches;
    private final int pageSize;

    GlobalBackfill(GlobalRows rows, Outbox outbox, Shards shards, PlatformTransactionManager transactions,
                   GlobalSwitches switches,
                   @Value("${zangar.global.backfill-generation}") int generation,
                   @Value("${zangar.global.backfill-page:200}") int pageSize) {
        this.rows = rows;
        this.outbox = outbox;
        this.shards = shards;
        this.transaction = new TransactionTemplate(transactions);
        this.generation = generation;
        this.switches = switches;
        this.pageSize = Math.clamp(pageSize, 1, 500);
    }

    @Scheduled(initialDelayString = "${zangar.global.interval}", fixedDelayString = "${zangar.global.interval}")
    public void work() {
        for (int i = 0; i < PAGES_PER_ROUND && step(); i++) {
            // Small transactions, so that writers are not held back.
        }
    }

    /** One page of every unfinished kind; false when nothing is left or nothing is asked for. */
    public boolean step() {
        if (generation <= 0) {
            return false;
        }
        try {
            boolean more = false;
            for (String kind : globalKinds()) {
                more |= shards.onPrimary(() -> page(kind));
            }
            return switches.companies() ? more | shards.each(() -> page(PARTNER)).contains(true) : more;
        } catch (RuntimeException e) {
            log.warn("global backfill stopped, resumed later: {}", e.getClass().getSimpleName());
            return false;
        }
    }

    public boolean complete() {
        return generation > 0 && shards.onPrimary(() -> rows.backfillDone(generation, globalKinds()))
                && (!switches.companies()
                        || !shards.each(() -> rows.backfillDone(generation, List.of(PARTNER))).contains(false));
    }

    private List<String> globalKinds() {
        return switches.identity() ? GLOBAL_KINDS : List.of();
    }

    private boolean page(String kind) {
        return transaction.execute(tx -> {
            GlobalRows.Backfill state = rows.backfill(kind, generation);
            if (state.done()) {
                return false;
            }
            Page page = send(kind, state.cursor());
            rows.backfilled(kind, page.last(), page.size(), page.size() < pageSize);
            return page.size() == pageSize;
        });
    }

    private Page send(String kind, String after) {
        return switch (kind) {
            case "operator" -> send(rows.operatorsAfter(after, pageSize), after, (row, key) -> {
                outbox.append(Outbox.Change.of("identity.operator.state", "operator", row.subject(),
                        GlobalPayloads.operator(row)));
                return row.subject();
            });
            case "device" -> send(rows.devicesAfter(after, pageSize), after, (row, key) -> {
                String id = GlobalPayloads.deviceKey(row.app(), row.installationId());
                outbox.append(Outbox.Change.of("identity.device.state", "device", id, GlobalPayloads.device(row)));
                return id;
            });
            case "preference" -> send(rows.preferencesAfter(after, pageSize), after, (row, key) -> {
                outbox.appendFact(GlobalPayloads.preference(row));
                return row.subject() + ":" + row.app();
            });
            default -> send(rows.partnersAfter(after, pageSize, shards.elsewhere()), after, (row, key) -> {
                outbox.append(GlobalPayloads.partner(row));
                return row.id().toString();
            });
        };
    }

    private static <T> Page send(List<T> items, String after, BiFunction<T, String, String> sendOne) {
        String last = after;
        for (T item : items) {
            last = sendOne.apply(item, last);
        }
        return new Page(items.size(), last);
    }
}
