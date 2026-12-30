package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.ai.domain.AiProvider;
import com.zangar.homeservices.marketing.ai.domain.AiTowerPort;
import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import com.zangar.homeservices.marketing.ai.domain.InjectionGuard;
import com.zangar.homeservices.marketing.ai.infrastructure.AiAssistantRepository;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Agent tasks. Every check is made here, before the AI Tower port: feature flag, the agent's allow-list, both emergency stops, the
 * autonomy level (capped by the agent's own maximum) and the monthly cost limit. The answer is a text draft; nothing is applied.
 */
@Service
public class AiAgentService {
    private static final int OUTPUT_LIMIT = 4000;

    private final AiTowerPort tower;
    private final AiSettingsService settings;
    private final AiAssistantRepository repository;
    private final MarketingFlags flags;
    private final SpendGate spendGate;
    private final ToolRegistry tools = ToolRegistry.agentTools();

    AiAgentService(AiTowerPort tower, AiSettingsService settings, AiAssistantRepository repository, MarketingFlags flags,
                   SpendGate spendGate) {
        this.tower = tower;
        this.settings = settings;
        this.repository = repository;
        this.flags = flags;
        this.spendGate = spendGate;
    }

    public AgentTask submit(String actor, String agentId, String actionCode, String brief) {
        flags.require(AiMarketingService.FLAG);
        AgentCatalog.Agent agent = AgentCatalog.find(agentId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "agent_not_found", "Unknown agent"));
        AgentCatalog.Action action = authorize(agent, actionCode, brief);
        requirePolicy(agent, action);
        settings.requireBudget();

        boolean suspicious = InjectionGuard.looksLikeInjection(brief);
        PromptRegistry.Prompt prompt = PromptRegistry.forAgent(agent.id());
        String user = "Action: " + action.code() + "\n<facts>\n" + InjectionGuard.wrapUntrusted("task_brief", brief, 2000) + "\n</facts>";
        AiTowerPort.Task task = new AiTowerPort.Task(UUID.randomUUID(), agent.id(), action.code(), prompt.id(), prompt.version(),
                prompt.system(), user, InjectionGuard.redact(brief), action.requiresApproval(), suspicious, actor,
                OffsetDateTime.now(ZoneOffset.UTC).toString());
        tower.submit(task);
        tower.result(task.id()).ifPresent(this::record);
        return tower.result(task.id()).map(AiAgentService::view).orElseGet(() -> view(task, "PENDING", null, false, null));
    }

    public AgentTask task(UUID id) {
        return tower.result(id).map(AiAgentService::view)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "agent_task_not_found", "Task not found"));
    }

    /** The registry's role is the agent id, so an action outside the agent's allow-list is refused like any unknown tool. */
    private AgentCatalog.Action authorize(AgentCatalog.Agent agent, String actionCode, String brief) {
        if (AgentCatalog.FORBIDDEN_ACTIONS.contains(actionCode)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "agent_action_forbidden", "No agent may perform this action");
        }
        try {
            tools.authorize(actionCode, agent.id(), Map.of("brief", brief));
        } catch (ToolRegistry.ToolRejection e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "agent_action_not_allowed", "This agent cannot do that");
        }
        return agent.action(actionCode).orElseThrow();
    }

    /** External operations and autopilot are always off for agents, whatever the owner settings hold. */
    private void requirePolicy(AgentCatalog.Agent agent, AgentCatalog.Action action) {
        Settings s = settings.settings();
        AutonomyPolicy.Limits limits = new AutonomyPolicy.Limits(Math.min(s.autonomyLevel(), agent.maxAutonomy()),
                s.emergencyStop() || spendGate.emergencyStopped(), false, false, 0, 0, 0, 0, Set.of(), null);
        AutonomyPolicy.Decision d = AutonomyPolicy.decide(limits, new AutonomyPolicy.Action(action.code(), action.kind(), 0, 0, 0, 0),
                Instant.now());
        if (d.verdict() != AutonomyPolicy.Verdict.EXECUTE) {
            throw new ApiException(HttpStatus.CONFLICT, d.reason(), "Not permitted by the AI policy");
        }
    }

    private void record(AiTowerPort.Result r) {
        AiTowerPort.Task t = r.task();
        AiProvider.Result reply = r.reply();
        repository.insertRun(t.id(), t.action(), t.promptId(), t.promptVersion(), reply == null ? "none" : reply.provider(),
                reply == null ? "none" : reply.model(), reply != null && reply.mock(), reply == null ? "FAILED" : "SUCCEEDED",
                r.failureCode(), t.injectionSuspected(), t.brief(), null, t.requestedBy());
        if (reply != null) settings.recordUsage(t.id(), reply);
    }

    private static AgentTask view(AiTowerPort.Result r) {
        if (r.reply() == null) return view(r.task(), "FAILED", null, false, r.failureCode());
        String text = InjectionGuard.redact(r.reply().text());
        if (text.length() > OUTPUT_LIMIT) text = text.substring(0, OUTPUT_LIMIT);
        return view(r.task(), "SUCCEEDED", text, r.reply().mock(), null);
    }

    private static AgentTask view(AiTowerPort.Task t, String status, String output, boolean mock, String failure) {
        return new AgentTask(t.id(), t.agent(), t.action(), status, output, mock, true, t.requiresApproval(), t.injectionSuspected(),
                failure, t.requestedBy(), t.createdAt());
    }
}
