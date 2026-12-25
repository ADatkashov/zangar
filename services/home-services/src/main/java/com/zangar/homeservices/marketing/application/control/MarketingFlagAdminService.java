package com.zangar.homeservices.marketing.application.control;

import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.domain.MarketingFeatures.Flag;

/** Control switches a marketing feature flag; the change and its audit record share one transaction. */
@Service
public class MarketingFlagAdminService {
    private final MarketingFlags flags;
    private final MarketingAuditService audit;

    MarketingFlagAdminService(MarketingFlags flags, MarketingAuditService audit) {
        this.flags = flags;
        this.audit = audit;
    }

    @Transactional
    public Flag set(Jwt actor, String key, boolean enabled) {
        Flag f = flags.set(key, enabled, actor.getSubject());
        audit.record(actor, "marketing.flag." + (enabled ? "enable" : "disable"), key);
        return f;
    }
}
