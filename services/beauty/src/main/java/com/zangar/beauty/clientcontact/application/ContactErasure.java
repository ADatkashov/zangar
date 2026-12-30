package com.zangar.beauty.clientcontact.application;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.clientcontact.infrastructure.ContactErasureRepository;
import java.time.Clock;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

/** Retention of contact snapshots and their erasure at the client's request. */
@Service
public class ContactErasure {
    private static final Logger log = LoggerFactory.getLogger(ContactErasure.class);

    private final ContactErasureRepository repository;
    private final Clock clock;
    private final Duration retention;
    private final Shards shards;

    ContactErasure(ContactErasureRepository repository, Clock clock, Shards shards,
                   @Value("${zangar.client-contact.retention:P90D}") Duration retention) {
        this.repository = repository;
        this.clock = clock;
        this.retention = retention;
        this.shards = shards;
    }

    /**
     * Visits of one client may be on several shards, including the copies a moved city left behind. A shard that
     * cannot be written fails the request, so the client retries; the erasure is idempotent.
     */
    public void eraseMine(String consumer) {
        shards.each(() -> repository.eraseOf(consumer));
    }

    @Scheduled(initialDelayString = "${zangar.client-contact.erasure.initial-delay:PT2M}",
            fixedDelayString = "${zangar.client-contact.erasure.interval:PT1H}")
    public void eraseExpired() {
        shards.everyShard(() -> {
            int erased = repository.eraseFinishedBefore(clock.instant().minus(retention));
            if (erased > 0) log.info("erased client contact of {} finished visits", erased);
        }, failure -> log.warn("client contact erasure failed on a shard: {}", failure.getClass().getSimpleName()));
    }
}
