package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Anonymises partner leads past their retention date. Off by default, like account deletion: how long a business contact may
 * be kept is an owner decision. Until then Control lists them with retentionDue=true and erases them by hand.
 */
@Component
@ConditionalOnProperty(name = "zangar.marketing.partner-retention-enabled", havingValue = "true")
public class PartnerRetentionSweeper {
    private static final Logger LOG = LoggerFactory.getLogger(PartnerRetentionSweeper.class);
    static final String ACTOR = "system:retention";

    private final PartnerLeadRepository leads;

    PartnerRetentionSweeper(PartnerLeadRepository leads) {
        this.leads = leads;
    }

    @Scheduled(initialDelayString = "${zangar.marketing.partner-retention-initial-ms:60000}",
            fixedDelayString = "${zangar.marketing.partner-retention-ms:3600000}")
    @Transactional
    public void sweep() {
        var expired = leads.retentionExpired(200);
        expired.forEach(id -> leads.erase(id, ACTOR));
        if (!expired.isEmpty()) LOG.info("anonymised {} partner lead(s) past retention", expired.size());
    }
}
