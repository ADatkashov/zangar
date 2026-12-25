package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiApprovalService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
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

/** Approval Center (Control only). Every state change is audited; parameters of a request cannot be edited after creation. */
@RestController
@RequestMapping("/api/v1/control/marketing/ai/approvals")
class AiApprovalControlController {
    record RequestBodyDto(@NotNull UUID campaignId, @Size(max = 1000) String rationale, @Size(min = 8, max = 100) String idempotencyKey) {}

    record DecisionBody(@NotBlank @Pattern(regexp = "approve|reject|cancel") String decision, @Size(max = 300) String note) {}

    private final AiApprovalService approvals;
    private final JdbcClient jdbc;

    AiApprovalControlController(AiApprovalService approvals, JdbcClient jdbc) {
        this.approvals = approvals;
        this.jdbc = jdbc;
    }

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<AiApprovalService.Approval> list(@RequestParam(required = false) @Pattern(regexp = "[A-Z_]{4,20}") String status) {
        return approvals.list(status);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('ROLE_control')")
    @ResponseStatus(HttpStatus.CREATED)
    AiApprovalService.Approval request(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody RequestBodyDto b) {
        AiApprovalService.Approval a = approvals.request(actor.getSubject(), b.campaignId(), b.rationale(), b.idempotencyKey());
        ControlAudit.record(jdbc, actor, "marketing.ai.approval.request", a.id());
        return a;
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiApprovalService.Approval get(@PathVariable UUID id) {
        return approvals.get(id);
    }

    @PostMapping("/{id}/decision")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiApprovalService.Approval decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionBody b) {
        AiApprovalService.Approval a = approvals.decide(actor.getSubject(), id, b.decision(), b.note());
        ControlAudit.record(jdbc, actor, "marketing.ai.approval." + b.decision(), id);
        return a;
    }

    @PostMapping("/{id}/execute")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiApprovalService.Approval execute(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        AiApprovalService.Approval a = approvals.execute(actor.getSubject(), id);
        ControlAudit.record(jdbc, actor, "marketing.ai.approval.execute", id + ":" + a.status());
        return a;
    }
}
