package com.zangar.homeservices.marketing.application;

import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.simple.JdbcClient;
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
    static final Set<String> PAID_CHANNELS = Set.of("google_ads", "meta_ads", "tiktok_ads", "influencer");

    private final JdbcClient jdbc;
    private final CampaignService campaigns;
    private final MarketingPushService push;
    private final MarketingFlags flags;

    MarketingScheduler(JdbcClient jdbc, CampaignService campaigns, MarketingPushService push, MarketingFlags flags) {
        this.jdbc = jdbc;
        this.campaigns = campaigns;
        this.push = push;
        this.flags = flags;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.scheduler-initial-ms:60000}", fixedDelayString = "${zangar.marketing.scheduler-ms:60000}")
    public void tick() {
        record Row(UUID id, String channel) {}
        boolean paidAllowed = flags.enabled("marketing.ads_paid");
        List<Row> due = jdbc.sql("SELECT id, channel FROM mkt_campaign WHERE status = 'SCHEDULED' AND approval_status = 'approved' AND starts_at <= now() AND (ends_at IS NULL OR ends_at > now()) ORDER BY starts_at LIMIT 50")
                .query((rs, n) -> new Row(rs.getObject(1, UUID.class), rs.getString(2))).list();
        for (Row r : due) {
            if (PAID_CHANNELS.contains(r.channel()) && !paidAllowed) continue;
            attempt(() -> campaigns.act(ACTOR, r.id(), "launch", "start of period"), "launch", r.id());
        }
        List<UUID> ended = jdbc.sql("SELECT id FROM mkt_campaign WHERE status IN ('ACTIVE', 'PAUSED') AND ends_at IS NOT NULL AND ends_at <= now() ORDER BY ends_at LIMIT 50")
                .query(UUID.class).list();
        for (UUID id : ended) attempt(() -> campaigns.act(ACTOR, id, "complete", "end of period"), "complete", id);
        if (flags.enabled(MarketingPushService.FLAG)) {
            List<UUID> pushing = jdbc.sql("SELECT id FROM mkt_campaign WHERE status = 'ACTIVE' AND approval_status = 'approved' AND channel = 'push' LIMIT 20")
                    .query(UUID.class).list();
            for (UUID id : pushing) attempt(() -> push.dispatch(id, 200), "push", id);
        }
    }

    private void attempt(Runnable step, String what, UUID id) {
        try {
            step.run();
        } catch (RuntimeException e) {
            LOG.warn("marketing scheduler {} skipped for campaign {}: {}", what, id, e.toString());
        }
    }
}
