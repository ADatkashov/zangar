package com.zangar.beauty.clientcontact.application;

import com.zangar.beauty.clientcontact.infrastructure.ContactErasureRepository;
import java.time.Clock;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Retention of contact snapshots and their erasure at the client's request. */
@Service
public class ContactErasure {
    private static final Logger log = LoggerFactory.getLogger(ContactErasure.class);

    private final ContactErasureRepository repository;
    private final Clock clock;
    private final Duration retention;

    ContactErasure(ContactErasureRepository repository, Clock clock,
                   @Value("${zangar.client-contact.retention:P90D}") Duration retention) {
        this.repository = repository;
        this.clock = clock;
        this.retention = retention;
    }

    @Transactional
    public void eraseMine(String consumer) {
        repository.eraseOf(consumer);
    }

    @Scheduled(initialDelayString = "${zangar.client-contact.erasure.initial-delay:PT2M}",
            fixedDelayString = "${zangar.client-contact.erasure.interval:PT1H}")
    @Transactional
    public void eraseExpired() {
        int erased = repository.eraseFinishedBefore(clock.instant().minus(retention));
        if (erased > 0) log.info("erased client contact of {} finished visits", erased);
    }
}
