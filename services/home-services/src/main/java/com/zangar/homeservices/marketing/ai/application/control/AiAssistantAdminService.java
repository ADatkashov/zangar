package com.zangar.homeservices.marketing.ai.application.control;

import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.ai.application.AiMarketingService;
import com.zangar.homeservices.marketing.ai.application.AiModels.PlanResult;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.application.AiModels.SettingsInput;
import com.zangar.homeservices.marketing.ai.application.AiSettingsService;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;

/** Audited Control operations of the AI assistant. */
@Service
public class AiAssistantAdminService {
    private final AiSettingsService settings;
    private final AiMarketingService assistant;
    private final MarketingAuditService audit;

    AiAssistantAdminService(AiSettingsService settings, AiMarketingService assistant, MarketingAuditService audit) {
        this.settings = settings;
        this.assistant = assistant;
        this.audit = audit;
    }

    @Transactional
    public Settings updateSettings(Jwt actor, SettingsInput in) {
        Settings s = settings.updateSettings(actor.getSubject(), in);
        audit.record(actor, "marketing.ai.settings", "level=" + in.autonomyLevel() + ",stop=" + in.emergencyStop());
        return s;
    }

    /** Not transactional: no database transaction may span the provider call. */
    public PlanResult plan(Jwt actor, String brief) {
        PlanResult r = assistant.plan(actor.getSubject(), brief);
        audit.record(actor, "marketing.ai.plan", r.campaign().id().toString());
        return r;
    }
}
