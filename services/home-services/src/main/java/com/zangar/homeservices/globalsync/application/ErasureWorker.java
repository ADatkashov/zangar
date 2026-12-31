package com.zangar.homeservices.globalsync.application;

import com.zangar.homeservices.globalsync.infrastructure.ChannelStore;
import com.zangar.homeservices.shared.AccountErasure;
import com.zangar.homeservices.shared.Shards;
import java.util.List;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Acts on the deletions of {@code global_erasure}, on the primary shard: answers a pending one, and for an erased
 * person purges, disables the shared sign-in and confirms. A person this service cannot erase yet is left alone and
 * looked at again; the sign-in is never disabled before the platform has erased the account. It also sends again the
 * erasures an operator marked in {@code global_erasure_log} after a platform restore.
 */
@Component
@ConditionalOnProperty(name = "zangar.global.identity.enabled", havingValue = "true")
@Profile("!migrate")
public class ErasureWorker {
    private static final Logger log = LoggerFactory.getLogger(ErasureWorker.class);
    private static final int REPLAY_PAGE = 100;

    private final AccountErasure accounts;
    private final ChannelSync channel;
    private final ChannelStore store;
    private final Shards shards;
    private final TransactionTemplate transaction;

    ErasureWorker(AccountErasure accounts, ChannelSync channel, ChannelStore store, Shards shards,
            PlatformTransactionManager transactions) {
        this.accounts = accounts;
        this.channel = channel;
        this.store = store;
        this.shards = shards;
        this.transaction = new TransactionTemplate(transactions);
    }

    @Scheduled(initialDelayString = "${zangar.global.erasure-interval:PT10S}",
            fixedDelayString = "${zangar.global.erasure-interval:PT10S}")
    void scheduled() {
        run();
    }

    public void run() {
        shards.onPrimary(() -> {
            replay();
            List<String> subjects = store.waiting();
            for (String subject : subjects) {
                try {
                    step(subject);
                } catch (RuntimeException e) {
                    log.warn("platform deletion not finished, will retry: {}", e.getClass().getSimpleName());
                }
            }
            return null;
        });
    }

    private void replay() {
        Integer sent;
        do {
            sent = transaction.execute(t -> {
                List<String> subjects = store.claimReplays(REPLAY_PAGE);
                subjects.forEach(channel::erased);
                return subjects.size();
            });
        } while (sent != null && sent == REPLAY_PAGE);
    }

    private void step(String subject) {
        Boolean purged = transaction.execute(t -> {
            Optional<ChannelStore.Erasure> found = store.lock(subject);
            if (found.isEmpty()) {
                return false;
            }
            ChannelStore.Erasure row = found.get();
            Optional<String> obstacle = accounts.obstacle(subject);
            if (row.erased()) {
                if (obstacle.isPresent()) {
                    log.warn("a person erased by the platform is held here: {}", obstacle.get());
                    return false;
                }
                accounts.purge(subject);
                return true;
            }
            if (!row.purgedHere()) {
                String answer = obstacle.map(reason -> "blocked:" + reason).orElse("cleared");
                if (!answer.equals(row.answer())) {
                    channel.answer(subject, obstacle.isPresent() ? "blocked" : "cleared", obstacle.orElse(null));
                    store.answered(subject, answer);
                }
            }
            return false;
        });
        if (Boolean.TRUE.equals(purged)) {
            // Apart from the purge, so that an unavailable Identity does not undo it.
            transaction.executeWithoutResult(t -> {
                if (store.lock(subject).isEmpty()) {
                    return;
                }
                accounts.disableSignIn(subject);
                channel.answer(subject, "acknowledged", null);
                store.finished(subject);
            });
        }
    }
}
