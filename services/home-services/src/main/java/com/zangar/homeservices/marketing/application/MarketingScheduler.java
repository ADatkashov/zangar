package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.PaidChannels;
import com.zangar.homeservices.marketing.infrastructure.CampaignRepository;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Moves approved campaigns through their period and sends active push campaigns. Off by default
 * (zangar.marketing.scheduler-enabled=true to enable). Every step reuses the audited state machine and the idempotent push
 * dispatch, so running on several instances or twice is safe. It never launches a paid-channel campaign while
 * marketing.ads_paid is off, and it never approves anything.
 */
@Component
@ConditionalOnProperty(name = "zangar.marketing.scheduler-enabled", havingValue = "true")
public class MarketingScheduler {
    private static final Logger LOG = LoggerFactory.getLogger(MarketingScheduler.class);
    static final String ACTOR = "system:scheduler";

    private final CampaignRepository repository;
    private final CampaignService campaigns;
    private final MarketingPushService push;
    private final MarketingFlags flags;
    private final SpendGate gate;

    MarketingScheduler(CampaignRepository repository, CampaignService campaigns, MarketingPushService push, MarketingFlags flags,
                       SpendGate gate) {
        this.repository = repository;
        this.campaigns = campaigns;
        this.push = push;
        this.flags = flags;
        this.gate = gate;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.scheduler-initial-ms:60000}", fixedDelayString = "${zangar.marketing.scheduler-ms:60000}")
    public void tick() {
        if (push.onReadCopy()) return;
        boolean paidAllowed = flags.enabled("marketing.ads_paid");
        for (var due : repository.dueForLaunch()) {
            if (PaidChannels.isPaid(due.channel()) && !paidAllowed) continue;
            attempt(() -> campaigns.act(ACTOR, due.id(), "launch", "start of period"), "launch", due.id());
        }
        // A running paid campaign stops as soon as the gate no longer holds (limit lowered or used up, new month, flag off).
        for (var running : repository.activeUnder(PaidChannels.all())) {
            attempt(() -> pauseIfBlocked(running.id()), "budget pause", running.id());
        }
        for (UUID id : repository.ended()) attempt(() -> campaigns.act(ACTOR, id, "complete", "end of period"), "complete", id);
        if (flags.enabled(MarketingPushService.FLAG)) {
            for (UUID id : repository.activePush()) attempt(() -> push.dispatch(id, 200), "push", id);
        }
    }

    private void pauseIfBlocked(UUID id) {
        var blockers = gate.status(campaigns.get(id)).blockers();
        if (!blockers.isEmpty()) campaigns.act(ACTOR, id, "pause", "spend gate: " + blockers.getFirst().code());
    }

    private void attempt(Runnable step, String what, UUID id) {
        try {
            step.run();
        } catch (RuntimeException e) {
            // The class only: an exception message can carry SQL values.
            LOG.warn("marketing scheduler {} skipped for campaign {} error={}", what, id, e.getClass().getSimpleName());
        }
    }
}
