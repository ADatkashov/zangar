package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.Lead;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadDetail;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadFilter;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadInput;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LeadSummary;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.LinkedActivity;
import com.zangar.homeservices.marketing.application.PartnerLeadModels.Suggestion;
import com.zangar.homeservices.marketing.domain.PartnerFunnel;
import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import com.zangar.homeservices.marketing.domain.PartnerLeadRules;
import com.zangar.homeservices.marketing.infrastructure.PartnerActivityRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerHistoryRepository;
import com.zangar.homeservices.marketing.infrastructure.PartnerLeadRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Clock;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Partner leads of Control. Audit entries carry the lead id only, never a contact. */
@Service
public class PartnerLeadService {
    private final PartnerLeadRepository leads;
    private final PartnerHistoryRepository history;
    private final PartnerActivityRepository activity;
    private final MarketingAuditService audit;
    private final Clock clock;

    PartnerLeadService(PartnerLeadRepository leads, PartnerHistoryRepository history, PartnerActivityRepository activity,
            MarketingAuditService audit, Clock clock) {
        this.clock = clock;
        this.leads = leads;
        this.history = history;
        this.activity = activity;
        this.audit = audit;
    }

    public ControlPage<LeadSummary> page(LeadFilter filter, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        return leads.page(filter, limit, offset);
    }

    @Transactional(readOnly = true)
    public LeadDetail get(UUID id) {
        Lead lead = require(id, false);
        return new LeadDetail(lead, history.stages(id), history.contacts(id), suggestion(lead));
    }

    @Transactional
    public LeadDetail create(Jwt actor, LeadInput in) {
        validate(in);
        LocalDate retention = retention(in.retentionUntil());
        UUID id = leads.insert(in, manager(in, actor.getSubject()), retention, actor.getSubject());
        history.stage(id, null, Stage.NEW_LEAD, null, actor.getSubject());
        audit.record(actor, "marketing.partner_lead.create", id);
        return get(id);
    }

    @Transactional
    public LeadDetail update(Jwt actor, UUID id, LeadInput in) {
        Lead lead = editable(id);
        validate(in);
        LocalDate retention = in.retentionUntil() == null || in.retentionUntil().equals(lead.retentionUntil())
                ? lead.retentionUntil() : retention(in.retentionUntil());
        leads.update(id, in, manager(in, lead.managerSubject()), retention);
        audit.record(actor, "marketing.partner_lead.update", id);
        return get(id);
    }

    @Transactional
    public LeadDetail move(Jwt actor, UUID id, Stage to, String lostReason) {
        Lead lead = editable(id);
        if ((to == Stage.LOST) != (lostReason != null)) {
            throw invalid("lost_reason_mismatch", "A lost reason is given exactly when the lead is lost");
        }
        if (!PartnerFunnel.canMove(lead.stage(), to)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_transition", "This stage change is not allowed");
        }
        leads.move(id, lead.stage(), to, lostReason);
        history.stage(id, lead.stage(), to, lostReason, actor.getSubject());
        audit.record(actor, "marketing.partner_lead.stage", id);
        return get(id);
    }

    @Transactional
    public LeadDetail contact(Jwt actor, UUID id, String channel, String outcome) {
        editable(id);
        history.contact(id, channel, outcome, actor.getSubject());
        audit.record(actor, "marketing.partner_lead.contact", id);
        return get(id);
    }

    /** Both null removes the links. An application that already has a partner brings that partner with it. */
    @Transactional
    public LeadDetail link(Jwt actor, UUID id, UUID applicationId, UUID partnerId) {
        editable(id);
        UUID partner = partnerId;
        if (applicationId != null) {
            var application = activity.application(applicationId).orElseThrow(PartnerLeadService::unknownLink);
            if (partner != null && application.partnerId() != null && !partner.equals(application.partnerId())) {
                throw invalid("link_mismatch", "The application belongs to another partner");
            }
            if (partner == null) partner = application.partnerId();
        }
        if (partner != null && !activity.partnerExists(partner)) throw unknownLink();
        if (leads.linkedElsewhere(id, applicationId, partner)) {
            throw new ApiException(HttpStatus.CONFLICT, "lead_link_taken", "Another lead already has this link");
        }
        leads.link(id, applicationId, partner);
        audit.record(actor, "marketing.partner_lead.link", id);
        return get(id);
    }

    /** Idempotent. History stays: it holds no personal data. */
    @Transactional
    public LeadDetail erase(Jwt actor, UUID id) {
        if (require(id, true).erasedAt() == null) {
            leads.erase(id, actor.getSubject());
            audit.record(actor, "marketing.partner_lead.erase", id);
        }
        return get(id);
    }

    private Suggestion suggestion(Lead lead) {
        var application = lead.applicationId() == null ? null : activity.application(lead.applicationId()).orElse(null);
        UUID partner = lead.partnerId() != null || application == null ? lead.partnerId() : application.partnerId();
        if (application == null && partner == null) {
            String reason = "beauty".equals(lead.direction()) ? "beauty_records_live_in_beauty_service" : "not_linked";
            return new Suggestion(null, false, reason, null);
        }
        LinkedActivity a = activity.activity(application == null ? null : application.status(), partner);
        Stage stage = PartnerFunnel.suggest(a.applicationStatus(), partner != null, a.firstServiceAt() != null,
                a.firstCompletedOrderAt() != null);
        boolean differs = stage != null && lead.stage() != stage && lead.stage() != Stage.RETAINED;
        return new Suggestion(stage, differs, stage == null ? "records_support_no_stage" : null, a);
    }

    private Lead require(UUID id, boolean lock) {
        return leads.find(id, lock)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "lead_not_found", "Lead not found"));
    }

    private Lead editable(UUID id) {
        Lead lead = require(id, true);
        if (lead.erasedAt() != null) throw new ApiException(HttpStatus.CONFLICT, "lead_erased", "The lead has been erased");
        return lead;
    }

    private void validate(LeadInput in) {
        if (in.contactPhone() == null && in.contactEmail() == null) {
            throw invalid("contact_required", "A phone or an e-mail is required");
        }
        if (!"individual_specialist".equals(in.type()) && in.organisationName() == null) {
            throw invalid("organisation_name_required", "The organisation name is required");
        }
        if (!leads.cityExists(in.city())) throw invalid("unknown_city", "Unknown city");
    }

    private static String manager(LeadInput in, String fallback) {
        return in.managerSubject() == null ? fallback : in.managerSubject();
    }

    private LocalDate retention(LocalDate requested) {
        LocalDate date = PartnerLeadRules.retention(requested, LocalDate.now(clock.withZone(WireTime.ZONE)));
        if (date == null) throw invalid("invalid_retention", "The retention date must be in the future and within the maximum");
        return date;
    }

    private static ApiException unknownLink() {
        return invalid("lead_link_not_found", "The linked record does not exist");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }
}
