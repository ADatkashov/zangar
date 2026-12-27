package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.ExperimentModels.ExperimentView;
import com.zangar.homeservices.marketing.application.ExperimentService;
import com.zangar.homeservices.marketing.domain.ExperimentRules.Variant;

/** Audited experiment changes made by Control. */
@Service
public class ExperimentAdminService {
    private final ExperimentService experiments;
    private final MarketingAuditService audit;

    ExperimentAdminService(ExperimentService experiments, MarketingAuditService audit) {
        this.experiments = experiments;
        this.audit = audit;
    }

    @Transactional
    public ExperimentView create(Jwt actor, String key, String name, UUID campaignId, List<Variant> variants, Integer minSample) {
        ExperimentView v = experiments.create(actor.getSubject(), key, name, campaignId, variants, minSample);
        audit.record(actor, "marketing.experiment.create", v.id().toString());
        return v;
    }

    @Transactional
    public ExperimentView start(Jwt actor, UUID id) {
        ExperimentView v = experiments.start(id);
        audit.record(actor, "marketing.experiment.start", id.toString());
        return v;
    }

    @Transactional
    public ExperimentView stop(Jwt actor, UUID id) {
        ExperimentView v = experiments.stop(id);
        audit.record(actor, "marketing.experiment.stop", id.toString());
        return v;
    }
}
