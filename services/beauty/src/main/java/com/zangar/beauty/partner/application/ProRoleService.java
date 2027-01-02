package com.zangar.beauty.partner.application;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.partner.domain.ProRoleGranter;
import com.zangar.beauty.partner.domain.ProRoleStatus;
import com.zangar.beauty.partner.infrastructure.ProRoleGrantRepository;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository;
import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.time.Clock;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Keeps the request for the {@code pro} role durable and retries it until the identity provider accepts it. No
 * transaction spans the provider call, and granting the same role twice is harmless.
 */
@Service
public class ProRoleService {
    private static final Logger log = LoggerFactory.getLogger(ProRoleService.class);
    private static final int BATCH = 20;

    private final Shards shards;
    private final ProRoleGrantRepository grants;
    private final SpecialistAccountRepository accounts;
    private final ProRoleGranter granter;
    private final TransactionTemplate tx;
    private final Clock clock;
    private ScheduledExecutorService retries;

    ProRoleService(ProRoleGrantRepository grants, SpecialistAccountRepository accounts, ProRoleGranter granter,
                   PlatformTransactionManager txManager, Clock clock, Shards shards) {
        this.shards = shards;
        this.grants = grants;
        this.accounts = accounts;
        this.granter = granter;
        this.tx = new TransactionTemplate(txManager);
        this.clock = clock;
    }

    /** Part of a fresh redemption: the code has just been proven valid. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void request(String subject, UUID specialistId, UUID partnerId) {
        grants.request(subject, specialistId, clock.instant());
        accounts.addEvent(specialistId, partnerId, "pro", subject, "role_grant_pending", null);
    }

    public String status(String subject) {
        return grants.status(subject)
                .filter(status -> !status.equals("cancelled"))
                .orElse(ProRoleStatus.NOT_REQUESTED);
    }

    /** One attempt for a pending request; does nothing without a provider. */
    public void attempt(String subject) {
        if (!granter.configured()) return;
        var claim = tx.execute(s -> grants.claim(subject, clock.instant())).orElse(null);
        if (claim == null || !granter.grantPro(claim.subject())) return;
        tx.executeWithoutResult(s -> {
            if (grants.markGranted(claim.subject(), clock.instant())) {
                accounts.addEvent(claim.specialistId(), claim.partnerId(), "pro", claim.subject(), "role_granted", null);
            }
        });
    }

    public void retryDue() {
        if (!granter.configured()) return;
        shards.everyShard(() -> {
            tx.executeWithoutResult(s -> grants.cancelUnlinked());
            grants.due(clock.instant(), BATCH).forEach(this::attempt);
        }, e -> log.warn("pro role retry failed: {}", e.getClass().getSimpleName()));
    }

    @PostConstruct
    void start() {
        if (!granter.configured()) return;
        retries = Executors.newSingleThreadScheduledExecutor(Thread.ofPlatform().daemon().name("beauty-pro-role").factory());
        retries.scheduleWithFixedDelay(() -> {
            try {
                retryDue();
            } catch (RuntimeException e) {
                log.warn("pro role retry failed: {}", e.getClass().getSimpleName());
            }
        }, 30, 30, TimeUnit.SECONDS);
    }

    @PreDestroy
    void stop() {
        if (retries != null) retries.shutdownNow();
    }
}
