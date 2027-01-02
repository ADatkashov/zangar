package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignModels.HistoryEntry;
import com.zangar.homeservices.marketing.domain.CampaignRules;
import com.zangar.homeservices.marketing.domain.CampaignStateMachine;
import com.zangar.homeservices.marketing.infrastructure.CampaignRepository;

/** Campaign CRUD, approval and lifecycle. Every state change is recorded in the append-only campaign history. */
@Service
public class CampaignService {
    private final CampaignRepository repository;
    private final SpendGate gate;
    private final boolean fourEyes;

    CampaignService(CampaignRepository repository, SpendGate gate, @Value("${zangar.marketing.four-eyes:false}") boolean fourEyes) {
        this.repository = repository;
        this.gate = gate;
        this.fourEyes = fourEyes;
    }

    public List<CampaignView> list(String status, UUID partnerId) {
        return repository.list(status, partnerId);
    }

    public CampaignView get(UUID id) {
        return repository.find(id).orElseThrow(CampaignService::notFound);
    }

    public List<HistoryEntry> history(UUID id) {
        return repository.history(id);
    }

    private static void validate(CampaignInput in) {
        CampaignRules.recipients(in.audience()); // refuses an unknown audience
        CampaignRules.validateContent(in.startsAt(), in.endsAt(), in.budgetTotalTenge(), in.budgetDailyTenge(), in.fundingSource(), in.partnerId());
    }

    @Transactional
    public CampaignView create(String actor, CampaignInput in) {
        validate(in);
        UUID id = UUID.randomUUID();
        try {
            repository.insert(id, in, actor);
        } catch (DataIntegrityViolationException e) {
            throw invalidCampaign();
        }
        repository.addEvent(id, actor, "create", null, "DRAFT", null);
        return get(id);
    }

    @Transactional
    public CampaignView update(String actor, UUID id, CampaignInput in) {
        CampaignView cur = get(id);
        if (!CampaignStateMachine.editable(cur.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "campaign_not_editable", "Only a draft campaign can be edited");
        }
        validate(in);
        try {
            repository.update(id, in, actor);
        } catch (DataIntegrityViolationException e) {
            throw invalidCampaign();
        }
        // Editing invalidates a previous approval: the approved content must be the launched content.
        repository.resetApproval(id);
        repository.addEvent(id, actor, "update", cur.status(), cur.status(), null);
        return get(id);
    }

    /** DRAFT -> pending approval. Content must be complete enough to review. */
    @Transactional
    public CampaignView submit(String actor, UUID id) {
        CampaignView c = get(id);
        if (!"DRAFT".equals(c.status())) throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a draft can be submitted");
        if (c.startsAt() == null || c.endsAt() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "period_required", "Set the campaign period before approval");
        }
        repository.markPending(id);
        repository.addEvent(id, actor, "submit", c.status(), c.status(), null);
        return get(id);
    }

    @Transactional
    public CampaignView review(String actor, UUID id, boolean approve, String note) {
        CampaignView c = get(id);
        if (!"pending".equals(c.approvalStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The campaign is not waiting for approval");
        }
        if (fourEyes && actor.equals(c.createdBy())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "four_eyes", "A campaign cannot be approved by its author");
        }
        repository.setApproval(id, approve ? "approved" : "rejected");
        repository.addEvent(id, actor, approve ? "approve" : "reject", c.status(), c.status(), note);
        return get(id);
    }

    /** schedule | launch | pause | resume | complete | cancel | fail | archive. */
    @Transactional
    public CampaignView act(String actor, UUID id, String action, String note) {
        boolean starts = "launch".equals(action) || "resume".equals(action);
        // Gate lock before the campaign lock, the same order as the emergency stop uses.
        if (starts) gate.lockForLaunch();
        // Lock the row so two concurrent transitions cannot both pass the state check.
        repository.lock(id).orElseThrow(CampaignService::notFound);
        CampaignView c = get(id);
        String to = CampaignRules.transition(c.status(), c.approvalStatus(), c.startsAt(), c.endsAt(), action);
        if (starts) gate.requireLaunchAllowed(c);
        repository.setStatus(id, to, "fail".equals(action) ? note : null);
        repository.addEvent(id, actor, action, c.status(), to, note);
        return get(id);
    }

    /** A copy is always a fresh DRAFT that needs its own approval; partner, budget and creative are carried over. */
    @Transactional
    public CampaignView duplicate(String actor, UUID id) {
        CampaignView c = get(id);
        CampaignInput in = new CampaignInput(c.name() + " (copy)", c.objective(), c.channel(), c.services(), c.cities(), c.audience(),
                c.creative(), c.landingDeepLink(), null, null, c.budgetTotalTenge(), c.budgetDailyTenge(), c.fundingSource(), c.partnerId());
        CampaignView copy = create(actor, in);
        repository.addEvent(copy.id(), actor, "duplicate", null, "DRAFT", "from " + id);
        return get(copy.id());
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found");
    }

    private static ApiException invalidCampaign() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_campaign", "The campaign parameters are invalid");
    }
}
