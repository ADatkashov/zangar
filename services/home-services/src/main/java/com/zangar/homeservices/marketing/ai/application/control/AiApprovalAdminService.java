package com.zangar.homeservices.marketing.ai.application.control;

import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.ai.application.AiApprovalService;
import com.zangar.homeservices.marketing.ai.application.AiModels.Approval;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;

/** Audited Control operations of the Approval Center. Each approval step commits on its own, then is audited. */
@Service
public class AiApprovalAdminService {
    private final AiApprovalService approvals;
    private final MarketingAuditService audit;

    AiApprovalAdminService(AiApprovalService approvals, MarketingAuditService audit) {
        this.approvals = approvals;
        this.audit = audit;
    }

    public Approval request(Jwt actor, UUID campaignId, String rationale, String idempotencyKey) {
        Approval a = approvals.request(actor.getSubject(), campaignId, rationale, idempotencyKey);
        audit.record(actor, "marketing.ai.approval.request", a.id());
        return a;
    }

    public Approval decide(Jwt actor, UUID id, String decision, String note) {
        Approval a = approvals.decide(actor.getSubject(), id, decision, note);
        audit.record(actor, "marketing.ai.approval." + decision, id);
        return a;
    }

    public Approval execute(Jwt actor, UUID id) {
        Approval a = approvals.execute(actor.getSubject(), id);
        audit.record(actor, "marketing.ai.approval.execute", id + ":" + a.status());
        return a;
    }
}
