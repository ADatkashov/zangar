package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiAgentService;
import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.ai.application.AiModels.TaskFilter;
import com.zangar.homeservices.marketing.ai.application.control.AiAgentAdminService;
import com.zangar.homeservices.marketing.ai.application.control.AiDraftReviewService;
import com.zangar.homeservices.marketing.ai.application.control.AiDraftReviewService.Conversion;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.application.ContentModels.ContentInput;
import com.zangar.homeservices.marketing.application.ContentModels.ContentItem;
import com.zangar.homeservices.marketing.application.ContentModels.Variants;
import com.zangar.homeservices.marketing.domain.ContentRules;
import com.zangar.homeservices.marketing.domain.ContentRules.Variant;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Marketing agent registry, draft-only tasks and their human review (Control only). Nothing applies, publishes or sends output. */
@RestController
@RequestMapping("/api/v1/control/marketing/ai")
class AiAgentControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private static final String MARKETING_APPROVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_APPROVE')";

    record TaskBody(@NotBlank @Size(max = 40) String action, @NotBlank @Size(max = 2000) String brief) {}

    record ReviewBody(@Size(max = 300) String note) {}

    /** The text goes to one language; {@code body} replaces the agent's text when the person edited it. */
    record ContentFromTaskBody(@NotBlank @Pattern(regexp = ContentRules.TYPES) String type,
            @NotBlank @Pattern(regexp = "ru|kk|en") String locale, @NotBlank @Size(max = 120) String name,
            @NotBlank @Size(max = ContentRules.MAX_TITLE) String title, @Size(max = ContentRules.MAX_BODY) String body,
            @Size(max = 20) List<@Pattern(regexp = "^[a-z][a-z-]{1,39}$") String> cities,
            @Size(max = 20) List<@Pattern(regexp = "^[a-z][a-z0-9_-]{1,39}$") String> services, UUID campaignId) {
        ContentInput toInput(String draft) {
            String text = ControlQuery.blankToNull(body);
            Variant v = new Variant(title.strip(), text == null ? draft : text, null);
            Variants variants = new Variants("ru".equals(locale) ? v : null, "kk".equals(locale) ? v : null,
                    "en".equals(locale) ? v : null);
            return new ContentInput(name.strip(), variants, cities == null ? List.of() : cities,
                    services == null ? List.of() : services, campaignId);
        }
    }

    private final AiAgentService agents;
    private final AiAgentAdminService admin;

    private final AiDraftReviewService reviews;

    AiAgentControlController(AiAgentService agents, AiAgentAdminService admin, AiDraftReviewService reviews) {
        this.agents = agents;
        this.admin = admin;
        this.reviews = reviews;
    }

    @GetMapping("/agents")
    @PreAuthorize(MARKETING_READ)
    List<AgentCatalog.Agent> list() {
        return AgentCatalog.agents();
    }

    @PostMapping("/agents/{agent}/tasks")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    AgentTask submit(@AuthenticationPrincipal Jwt actor, @PathVariable String agent, @Valid @RequestBody TaskBody b) {
        return admin.submit(actor, agent, b.action(), b.brief());
    }

    @GetMapping("/agent-tasks/{id}")
    @PreAuthorize(MARKETING_READ)
    AgentTask task(@PathVariable UUID id) {
        return agents.task(id);
    }

    @GetMapping("/agent-tasks")
    @PreAuthorize(MARKETING_READ)
    ControlPage<AgentTask> tasks(@RequestParam(required = false) String agent, @RequestParam(required = false) String status,
            @RequestParam(required = false) String reviewStatus, @RequestParam(defaultValue = "50") int limit,
            @RequestParam(defaultValue = "0") int offset) {
        return agents.page(new TaskFilter(agent, status, reviewStatus), limit, offset);
    }

    @PostMapping("/agent-tasks/{id}/approve")
    @PreAuthorize(MARKETING_APPROVE)
    AgentTask approve(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ReviewBody b) {
        return reviews.review(actor, id, true, ControlQuery.blankToNull(b.note()));
    }

    @PostMapping("/agent-tasks/{id}/reject")
    @PreAuthorize(MARKETING_APPROVE)
    AgentTask reject(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ReviewBody b) {
        return reviews.review(actor, id, false, ControlQuery.blankToNull(b.note()));
    }

    @PostMapping("/agent-tasks/{id}/content")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    ContentItem toContent(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ContentFromTaskBody b) {
        return reviews.toContent(actor, id, new Conversion(b.type(), b.toInput(agents.task(id).output())));
    }
}
