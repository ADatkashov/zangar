package com.zangar.beauty.global.application;

import com.zangar.beauty.global.infrastructure.GlobalRows;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.Shards;
import com.zangar.globaldata.producer.Outbox;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.node.JsonNodeFactory;
import tools.jackson.databind.node.ObjectNode;

/**
 * Account deletion (platform-core README, "Deletion"): answers a pending request with {@code cleared} or
 * {@code blocked}, and on the account tombstone removes what this service holds about the person and confirms it.
 * Every step can be repeated. It also sends again the erasures an operator marked after a platform restore.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.identity.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalErasure {
    private static final Logger log = LoggerFactory.getLogger(GlobalErasure.class);
    private static final int REPLAY_PAGE = 100;

    private final GlobalRows rows;
    private final Outbox outbox;
    private final GlobalEvents events;
    private final Shards shards;
    private final TransactionTemplate transaction;
    private final Set<String> bootstrap;

    GlobalErasure(GlobalRows rows, Outbox outbox, GlobalEvents events, Shards shards,
                  PlatformTransactionManager transactions,
                  @Value("${zangar.control.bootstrap-super-admins:}") List<String> bootstrap) {
        this.rows = rows;
        this.outbox = outbox;
        this.events = events;
        this.shards = shards;
        this.transaction = new TransactionTemplate(transactions);
        this.bootstrap = bootstrap.stream().map(String::strip).collect(Collectors.toSet());
    }

    @Scheduled(initialDelayString = "${zangar.global.interval}", fixedDelayString = "${zangar.global.interval}")
    public void work() {
        replay();
        for (GlobalRows.Erasure erasure : shards.onPrimary(rows::erasures)) {
            try {
                if (erasure.state().equals("ERASED")) {
                    purge(erasure.subject());
                } else {
                    answer(erasure);
                }
            } catch (RuntimeException e) {
                // The class only: a database message can quote the subject.
                log.warn("deletion request not handled, retried later: {}", e.getClass().getSimpleName());
            }
        }
    }

    /** Queues {@code identity.account.erased} again for every marked row of the erasure log, page by page. */
    private void replay() {
        int[] sent = {REPLAY_PAGE};
        while (sent[0] == REPLAY_PAGE) {
            primary(() -> {
                List<String> subjects = rows.claimReplays(REPLAY_PAGE);
                subjects.forEach(subject -> outbox.appendFact(Outbox.Change.of(
                        "identity.account.erased", "account", subject, payload(subject))));
                sent[0] = subjects.size();
            });
        }
    }

    private void answer(GlobalRows.Erasure erasure) {
        String subject = erasure.subject();
        String reason = bootstrap.contains(subject) ? "operator_role" : shards.each(
                        () -> rows.deletionBlockers(subject, shards.elsewhere())).stream()
                .flatMap(List::stream).sorted().findFirst().orElse(null);
        String answer = reason == null ? "cleared" : "blocked:" + reason;
        if (answer.equals(erasure.answer())) {
            return;
        }
        ObjectNode payload = payload(subject);
        if (reason != null) {
            payload.put("reason", reason);
        }
        primary(() -> {
            outbox.appendFact(Outbox.Change.of(
                    "identity.erasure." + (reason == null ? "cleared" : "blocked"), "erasure", subject, payload));
            rows.answered(subject, answer);
        });
    }

    private void purge(String subject) {
        primary(() -> rows.logErasure(subject));
        boolean complete = !shards.each(() -> transaction.execute(tx -> purgeShard(subject))).contains(false);
        if (!complete) {
            return; // a city is being moved: the next round finishes before confirming
        }
        primary(() -> {
            outbox.appendFact(Outbox.Change.of("identity.erasure.acknowledged", "erasure", subject, payload(subject)));
            outbox.appendFact(Outbox.Change.of("trust.subject.erased", "subject", UUID.randomUUID().toString(),
                    payload(subject)));
            rows.erasureDone(subject);
        });
    }

    private boolean purgeShard(String subject) {
        List<UUID> salons = rows.partnersOfMember(subject);
        rows.devicesOf(subject).forEach(d -> outbox.erase("device",
                GlobalPayloads.deviceKey(d.app(), d.installationId())));
        outbox.erase("operator", subject);
        List.of("client", "business", "pro").forEach(app -> outbox.erase("preference", subject + ":" + app + ":push"));
        outbox.redactDeadLetters("actor", subject, "erased:local");
        outbox.redactDeadLetters("resourceId", subject, "erased:local");
        rows.erase(subject);
        // A queued profile may still name the person as a member: replaced by the profile without them.
        salons.forEach(salon -> {
            outbox.erase("company_profile", salon.toString());
            events.partnerChanged(salon);
        });
        return !rows.purgeBlockedByMove(subject);
    }

    private void primary(Runnable work) {
        shards.onPrimary(() -> {
            transaction.executeWithoutResult(tx -> work.run());
            return null;
        });
    }

    private static ObjectNode payload(String subject) {
        return JsonNodeFactory.instance.objectNode().put("subject", subject);
    }
}
