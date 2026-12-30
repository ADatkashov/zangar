package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.application.PartnerLeadModels.RetentionView;
import com.zangar.homeservices.marketing.domain.PartnerRetentionPolicy;
import com.zangar.homeservices.marketing.infrastructure.MarketingAuditRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import com.zangar.homeservices.shared.WireTime;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Removes partner lead contacts. Two independent rules: unprocessed leads older than {@link PartnerRetentionPolicy#days}
 * (on by default, preliminary 90 days) are anonymised or deleted as configured; leads past their own {@code retentionUntil}
 * date are anonymised only when switched on, because those periods are not decided yet. Every removal is audited with the lead
 * id only. Running it twice changes nothing.
 */
@Component
public class PartnerRetentionSweeper {
    private static final Logger LOG = LoggerFactory.getLogger(PartnerRetentionSweeper.class);
    static final String ACTOR = "system:retention";
    private static final String ANONYMISE = "marketing.partner_lead.retention_anonymise";
    private static final String DELETE = "marketing.partner_lead.retention_delete";
    private static final int BATCH = 200;

    private final PartnerLeadRepository leads;
    private final MarketingAuditRepository audit;
    private final Clock clock;
    private final PartnerRetentionPolicy policy;
    private final boolean dated;

    PartnerRetentionSweeper(PartnerLeadRepository leads, MarketingAuditRepository audit, Clock clock,
            @Value("${zangar.marketing.partner-retention.unprocessed-enabled:true}") boolean enabled,
            @Value("${zangar.marketing.partner-retention.unprocessed-days:" + PartnerRetentionPolicy.DEFAULT_DAYS + "}") int days,
            @Value("${zangar.marketing.partner-retention.unprocessed-action:anonymise}") String action,
            @Value("${zangar.marketing.partner-retention-enabled:false}") boolean dated) {
        this.leads = leads;
        this.audit = audit;
        this.clock = clock;
        this.policy = PartnerRetentionPolicy.of(enabled, days, action);
        this.dated = dated;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.partner-retention-initial-ms:60000}",
            fixedDelayString = "${zangar.marketing.partner-retention-ms:3600000}")
    @Transactional
    public void sweep() {
        int removed = 0;
        if (policy.enabled()) {
            for (UUID id : leads.unprocessedBefore(cutoff(), BATCH)) {
                if (policy.action() == PartnerRetentionPolicy.Action.DELETE) {
                    leads.delete(id);
                    audit.recordSystem(ACTOR, DELETE, id);
                } else {
                    anonymise(id);
                }
                removed++;
            }
        }
        if (dated) {
            for (UUID id : leads.retentionExpired(BATCH)) {
                anonymise(id);
                removed++;
            }
        }
        if (removed > 0) LOG.info("removed the personal data of {} partner lead(s) past retention", removed);
    }

    @Transactional(readOnly = true)
    public RetentionView view() {
        var nextDue = policy.enabled() ? leads.oldestUnprocessed()
                .map(at -> at.atZoneSameInstant(WireTime.ZONE).toLocalDate().plusDays(policy.days())).orElse(null) : null;
        return new RetentionView(true, policy.enabled(), policy.days(), policy.action().name().toLowerCase(java.util.Locale.ROOT),
                policy.enabled() ? leads.countUnprocessedBefore(cutoff()) : 0, nextDue, dated, audit.count(ACTOR, ANONYMISE),
                audit.count(ACTOR, DELETE), audit.last(ACTOR).orElse(null));
    }

    private void anonymise(UUID id) {
        leads.erase(id, ACTOR);
        audit.recordSystem(ACTOR, ANONYMISE, id);
    }

    private OffsetDateTime cutoff() {
        return OffsetDateTime.now(clock).minusDays(policy.days());
    }
}
