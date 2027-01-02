package com.zangar.homeservices.marketing.ai.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.ai.application.AiModels.Approval;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.marketing.ai.domain.AutonomyPolicy;
import com.zangar.homeservices.marketing.ai.infrastructure.AiApprovalRepository;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.domain.PaidChannels;

/**
 * Approval Center. The backend derives kind and spend from the stored campaign (a requester cannot understate them), re-checks the
 * autonomy policy at request, approval and execution time, and keeps approved parameters immutable (DB trigger). Autopilot execution
 * is not implemented: every request waits for a human.
 */
@Service
public class AiApprovalService {
    private static final Duration TTL = Duration.ofHours(48);

    private final AiApprovalRepository repository;
    private final MarketingFlags flags;
    private final CampaignService campaigns;
    private final AiSettingsService settings;
    private final ObjectMapper mapper;
    private final boolean fourEyes;

    AiApprovalService(AiApprovalRepository repository, MarketingFlags flags, CampaignService campaigns, AiSettingsService settings,
                      ObjectMapper mapper, @Value("${zangar.marketing.four-eyes:false}") boolean fourEyes) {
        this.repository = repository;
        this.flags = flags;
        this.campaigns = campaigns;
        this.settings = settings;
        this.mapper = mapper;
        this.fourEyes = fourEyes;
    }

    public List<Approval> list(String status) {
        repository.expireDue();
        return repository.list(status);
    }

    public Approval get(UUID id) {
        repository.expireDue();
        return repository.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "approval_not_found", "Approval not found"));
    }

    public Approval request(String actor, UUID campaignId, String rationale, String idempotencyKey) {
        requireHuman(actor);
        flags.require(AiMarketingService.FLAG);
        if (idempotencyKey != null) {
            var existing = repository.findByIdempotencyKey(actor, idempotencyKey);
            if (existing.isPresent()) return get(existing.get());
        }
        CampaignView c = campaigns.get(campaignId);
        boolean external = PaidChannels.isPaid(c.channel());
        AutonomyPolicy.Kind kind = external ? AutonomyPolicy.Kind.EXTERNAL_SPEND : AutonomyPolicy.Kind.INTERNAL_CHANGE;
        if (external) flags.require("marketing.ads_paid");
        long spend = external ? c.budgetTotalTenge() : 0;
        if (external && spend <= 0) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "budget_required", "A paid campaign needs a budget");
        check(kind, spend);
        UUID id = UUID.randomUUID();
        try {
            repository.insert(id, kind.name(), mapper.writeValueAsString(java.util.Map.of("campaignId", campaignId.toString())), spend,
                    rationale, idempotencyKey, actor, OffsetDateTime.now().plus(TTL));
        } catch (DuplicateKeyException e) {
            return get(repository.findByIdempotencyKey(actor, idempotencyKey).orElseThrow());
        }
        return get(id);
    }

    public Approval decide(String actor, UUID id, String decision, String note) {
        requireHuman(actor);
        Approval a = get(id);
        if (!"PENDING_APPROVAL".equals(a.status()) && !("cancel".equals(decision) && "APPROVED".equals(a.status()))) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is " + a.status());
        }
        String to;
        switch (decision) {
            case "approve" -> {
                if (fourEyes && actor.equals(a.requestedBy())) {
                    throw new ApiException(HttpStatus.FORBIDDEN, "four_eyes", "A request cannot be approved by its author");
                }
                check(AutonomyPolicy.Kind.valueOf(a.kind()), a.spendTenge());
                to = "APPROVED";
            }
            case "reject" -> to = "REJECTED";
            case "cancel" -> to = "CANCELLED";
            default -> throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_decision", "Unknown decision");
        }
        if (repository.decide(id, a.status(), to, actor, note) != 1) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval changed, reload it");
        }
        return get(id);
    }

    /** Runs the approved action once. The claim is an atomic status change, so a double click or retry cannot execute twice. */
    public Approval execute(String actor, UUID id) {
        requireHuman(actor);
        Approval a = get(id);
        if (!"APPROVED".equals(a.status())) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is " + a.status());
        check(AutonomyPolicy.Kind.valueOf(a.kind()), a.spendTenge());
        if (repository.claim(id) != 1) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The approval is already being executed");
        try {
            campaigns.act(actor, a.campaignId(), "launch", "approval " + id);
            repository.markExecuted(id);
        } catch (RuntimeException e) {
            String code = e instanceof ApiException ae ? ae.code() : "execution_error";
            repository.markFailed(id, code.length() > 60 ? code.substring(0, 60) : code);
        }
        return get(id);
    }

    /** An agent can neither ask for, decide nor run an approval, its own included, whatever the four-eyes setting is. */
    private static void requireHuman(String actor) {
        if (actor.startsWith(AgentCatalog.PRINCIPAL_PREFIX)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "agent_not_permitted", "Agents cannot use the Approval Center");
        }
    }

    /** Policy check against owner settings and registered spend; called at request, approval and execution time. */
    private void check(AutonomyPolicy.Kind kind, long spend) {
        Settings s = settings.settings();
        long today = repository.executedSpend(true);
        long total = repository.executedSpend(false);
        AutonomyPolicy.Limits limits = new AutonomyPolicy.Limits(s.autonomyLevel(), s.emergencyStop(), s.externalOpsEnabled(), false,
                s.maxDailySpendTenge(), s.maxTotalSpendTenge(), 0, 0, Set.of(), null);
        AutonomyPolicy.Decision d = AutonomyPolicy.decide(limits, new AutonomyPolicy.Action("launch_campaign", kind, spend, 0, today, total), Instant.now());
        if (d.verdict() == AutonomyPolicy.Verdict.DENY) throw new ApiException(HttpStatus.CONFLICT, d.reason(), "Not permitted by the AI policy");
    }
}
