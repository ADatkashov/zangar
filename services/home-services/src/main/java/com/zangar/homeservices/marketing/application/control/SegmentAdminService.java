package com.zangar.homeservices.marketing.application.control;

import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.application.SegmentModels.SegmentView;
import com.zangar.homeservices.marketing.application.SegmentService;
import com.zangar.homeservices.marketing.domain.Audience;

/** Audited segment changes made by Control. */
@Service
public class SegmentAdminService {
    private final SegmentService segments;
    private final MarketingAuditService audit;

    SegmentAdminService(SegmentService segments, MarketingAuditService audit) {
        this.segments = segments;
        this.audit = audit;
    }

    @Transactional
    public SegmentView create(Jwt actor, Audience audience, String name, JsonNode rule) {
        SegmentView v = segments.create(actor.getSubject(), audience, name, rule);
        audit.record(actor, "marketing.segment.create", v.id());
        return v;
    }

    @Transactional
    public SegmentView deactivate(Jwt actor, UUID id) {
        SegmentView v = segments.deactivate(id);
        audit.record(actor, "marketing.segment.deactivate", id);
        return v;
    }
}
