package com.zangar.homeservices.marketing.ai.application.control;

import com.zangar.homeservices.marketing.ai.application.AiAgentService;
import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

/** Audited Control submission of agent tasks. */
@Service
public class AiAgentAdminService {
    private final AiAgentService agents;
    private final MarketingAuditService audit;

    AiAgentAdminService(AiAgentService agents, MarketingAuditService audit) {
        this.agents = agents;
        this.audit = audit;
    }

    /** Not transactional: no database transaction may span the provider call. */
    public AgentTask submit(Jwt actor, String agent, String action, String brief) {
        AgentTask task = agents.submit(actor.getSubject(), agent, action, brief);
        audit.record(actor, "marketing.ai.agent_task", task.agent() + ":" + task.id());
        return task;
    }
}
