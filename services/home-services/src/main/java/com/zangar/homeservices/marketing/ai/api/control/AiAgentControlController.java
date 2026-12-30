package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiAgentService;
import com.zangar.homeservices.marketing.ai.application.AiModels.AgentTask;
import com.zangar.homeservices.marketing.ai.application.control.AiAgentAdminService;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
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
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Marketing agent registry and draft-only tasks (Control only). No endpoint applies, publishes or sends a task's output. */
@RestController
@RequestMapping("/api/v1/control/marketing/ai")
class AiAgentControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record TaskBody(@NotBlank @Size(max = 40) String action, @NotBlank @Size(max = 2000) String brief) {}

    private final AiAgentService agents;
    private final AiAgentAdminService admin;

    AiAgentControlController(AiAgentService agents, AiAgentAdminService admin) {
        this.agents = agents;
        this.admin = admin;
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
}
