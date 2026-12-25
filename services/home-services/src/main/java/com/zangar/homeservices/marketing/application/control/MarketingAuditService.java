package com.zangar.homeservices.marketing.application.control;

import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.infrastructure.MarketingAuditRepository;

/** Control audit trail of marketing changes; written through the caller's transaction. */
@Service
public class MarketingAuditService {
    private final MarketingAuditRepository repository;

    MarketingAuditService(MarketingAuditRepository repository) {
        this.repository = repository;
    }

    public void record(Jwt actor, String action, Object resource) {
        repository.record(actor, action, resource);
    }
}
