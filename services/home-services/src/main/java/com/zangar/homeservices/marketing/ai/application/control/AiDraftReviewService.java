package com.zangar.homeservices.marketing.ai.application.control;

import com.zangar.homeservices.marketing.ai.application.AiAgentService;
import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.ai.infrastructure.AiAgentTaskRepository;
import com.zangar.homeservices.marketing.application.ContentModels.ContentInput;
import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.MarketingMetrics;
import com.zangar.homeservices.marketing.application.control.ContentLibraryService;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;
import com.zangar.homeservices.web.ApiException;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * A human's verdict on an agent draft, and turning an approved one into a library draft. Approval applies, publishes and sends
 * nothing; the library item starts as a draft and needs its own review by someone who did not write it.
 */
@Service
public class AiDraftReviewService {
    private final AiAgentService agents;
    private final AiAgentTaskRepository tasks;
    private final ContentLibraryService library;
    private final MarketingAuditService audit;
    private final MarketingMetrics metrics;

    AiDraftReviewService(AiAgentService agents, AiAgentTaskRepository tasks, ContentLibraryService library,
                         MarketingAuditService audit, MarketingMetrics metrics) {
        this.agents = agents;
        this.tasks = tasks;
        this.library = library;
        this.audit = audit;
        this.metrics = metrics;
    }

    /** The agent's text as approved; the person may have shortened or corrected it. */
    public record Conversion(String type, ContentInput in) {}

    @Transactional
    public AgentTask review(Jwt actor, UUID id, boolean approve, String note) {
        requireHuman(actor);
        AgentTask task = locked(id);
        if (!"SUCCEEDED".equals(task.status()) || !task.requiresHumanApproval()) {
            throw new ApiException(HttpStatus.CONFLICT, "not_reviewable", "This task has no draft to review");
        }
        if (!"PENDING".equals(task.reviewStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "already_reviewed", "The draft was already reviewed");
        }
        String decision = approve ? "APPROVED" : "REJECTED";
        tasks.review(id, decision, actor.getSubject(), note);
        audit.record(actor, "marketing.ai.agent_draft." + decision.toLowerCase(Locale.ROOT), task.agent() + ":" + id);
        metrics.agentReview(task.agent(), decision);
        return agents.task(id);
    }

    @Transactional
    public ContentItem toContent(Jwt actor, UUID id, Conversion conversion) {
        requireHuman(actor);
        AgentTask task = locked(id);
        if (!"APPROVED".equals(task.reviewStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "not_approved", "Only an approved draft can become content");
        }
        if (task.contentItemId() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "already_converted", "This draft is already in the library");
        }
        return library.create(actor, conversion.type(), conversion.in(), id);
    }

    private AgentTask locked(UUID id) {
        tasks.lock(id);
        return agents.task(id);
    }

    /** Agents never approve, their own drafts included. */
    private static void requireHuman(Jwt actor) {
        if (actor.getSubject().startsWith(AgentCatalog.PRINCIPAL_PREFIX)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "agent_not_permitted", "Agents cannot review drafts");
        }
    }
}
