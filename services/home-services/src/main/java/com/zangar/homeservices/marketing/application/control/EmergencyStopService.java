package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.marketing.application.BudgetModels.StopState;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.infrastructure.BudgetRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The marketing Emergency Stop. Engaging pauses every active paid campaign in the same transaction; the spend gate and the push
 * dispatch read the switch. Releasing resumes nothing by itself.
 */
@Service
public class EmergencyStopService {
    private final BudgetRepository budgets;
    private final CampaignService campaigns;
    private final MarketingAuditService audit;

    EmergencyStopService(BudgetRepository budgets, CampaignService campaigns, MarketingAuditService audit) {
        this.budgets = budgets;
        this.campaigns = campaigns;
        this.audit = audit;
    }

    public StopState state() {
        return budgets.stop();
    }

    @Transactional
    public StopState engage(Jwt actor, String reason) {
        budgets.lockStopExclusive();
        if (!budgets.stop().engaged()) {
            budgets.setStop(true, reason, actor.getSubject());
            budgets.journal("emergency_engaged", null, null, null, null, null, reason, actor.getSubject());
            audit.record(actor, "marketing.emergency_stop.engage", "marketing");
        }
        List<UUID> paused = budgets.activePaidCampaigns();
        paused.forEach(id -> campaigns.act(actor.getSubject(), id, "pause", "emergency stop"));
        StopState s = budgets.stop();
        return new StopState(s.engaged(), s.reason(), s.changedBy(), s.changedAt(), paused);
    }

    @Transactional
    public StopState release(Jwt actor, String reason) {
        budgets.lockStopExclusive();
        if (budgets.stop().engaged()) {
            budgets.setStop(false, reason, actor.getSubject());
            budgets.journal("emergency_released", null, null, null, null, null, reason, actor.getSubject());
            audit.record(actor, "marketing.emergency_stop.release", "marketing");
        }
        return budgets.stop();
    }
}
