package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiApprovalService;
import com.zangar.homeservices.marketing.ai.application.AiModels.Approval;
import com.zangar.homeservices.marketing.ai.application.control.AiApprovalAdminService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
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

/** Approval Center (Control only). Every state change is audited; parameters of a request cannot be edited after creation. */
@RestController
@RequestMapping("/api/v1/control/marketing/ai/approvals")
class AiApprovalControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_APPROVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_APPROVE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record RequestBodyDto(@NotNull UUID campaignId, @Size(max = 1000) String rationale, @Size(min = 8, max = 100) String idempotencyKey) {}

    record DecisionBody(@NotBlank @Pattern(regexp = "approve|reject|cancel") String decision, @Size(max = 300) String note) {}

    private final AiApprovalService approvals;
    private final AiApprovalAdminService admin;

    AiApprovalControlController(AiApprovalService approvals, AiApprovalAdminService admin) {
        this.approvals = approvals;
        this.admin = admin;
    }

    @GetMapping
    @PreAuthorize(MARKETING_READ)
    List<Approval> list(@RequestParam(required = false) @Pattern(regexp = "[A-Z_]{4,20}") String status) {
        return approvals.list(status);
    }

    @PostMapping
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    Approval request(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody RequestBodyDto b) {
        return admin.request(actor, b.campaignId(), b.rationale(), b.idempotencyKey());
    }

    @GetMapping("/{id}")
    @PreAuthorize(MARKETING_READ)
    Approval get(@PathVariable UUID id) {
        return approvals.get(id);
    }

    @PostMapping("/{id}/decision")
    @PreAuthorize(MARKETING_APPROVE)
    Approval decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DecisionBody b) {
        return admin.decide(actor, id, b.decision(), b.note());
    }

    @PostMapping("/{id}/execute")
    @PreAuthorize(MARKETING_WRITE)
    Approval execute(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return admin.execute(actor, id);
    }
}
