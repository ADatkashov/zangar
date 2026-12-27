package com.zangar.homeservices.marketing.application.control;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignModels.HistoryEntry;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.MarketingPushService;
import com.zangar.homeservices.marketing.application.PushModels.DispatchResult;
import com.zangar.homeservices.marketing.domain.CampaignRules;

/** Control's campaign management: feature gate, the campaign use case and the audit record in one transaction. */
@Service
public class CampaignAdminService {
    private static final String FLAG = "marketing.campaigns";

    private final CampaignService campaigns;
    private final MarketingPushService push;
    private final MarketingFlags flags;
    private final MarketingAuditService audit;

    CampaignAdminService(CampaignService campaigns, MarketingPushService push, MarketingFlags flags, MarketingAuditService audit) {
        this.campaigns = campaigns;
        this.push = push;
        this.flags = flags;
        this.audit = audit;
    }

    public List<CampaignView> list(String status) {
        flags.require(FLAG);
        CampaignRules.requireKnownStatus(status);
        return campaigns.list(status, null);
    }

    public CampaignView get(UUID id) {
        flags.require(FLAG);
        return campaigns.get(id);
    }

    public List<HistoryEntry> history(UUID id) {
        flags.require(FLAG);
        campaigns.get(id);
        return campaigns.history(id);
    }

    @Transactional
    public CampaignView create(Jwt actor, CampaignInput in) {
        flags.require(FLAG);
        CampaignView c = campaigns.create(actor.getSubject(), in);
        audit.record(actor, "marketing.campaign.create", c.id());
        return c;
    }

    @Transactional
    public CampaignView update(Jwt actor, UUID id, CampaignInput in) {
        flags.require(FLAG);
        CampaignView c = campaigns.update(actor.getSubject(), id, in);
        audit.record(actor, "marketing.campaign.update", id);
        return c;
    }

    @Transactional
    public CampaignView submit(Jwt actor, UUID id) {
        flags.require(FLAG);
        audit.record(actor, "marketing.campaign.submit", id);
        return campaigns.submit(actor.getSubject(), id);
    }

    @Transactional
    public CampaignView approve(Jwt actor, UUID id, String note) {
        flags.require(FLAG);
        audit.record(actor, "marketing.campaign.approve", id);
        return campaigns.review(actor.getSubject(), id, true, note);
    }

    @Transactional
    public CampaignView reject(Jwt actor, UUID id, String note) {
        flags.require(FLAG);
        audit.record(actor, "marketing.campaign.reject", id);
        return campaigns.review(actor.getSubject(), id, false, note);
    }

    @Transactional
    public CampaignView duplicate(Jwt actor, UUID id) {
        flags.require(FLAG);
        CampaignView c = campaigns.duplicate(actor.getSubject(), id);
        audit.record(actor, "marketing.campaign.duplicate", c.id());
        return c;
    }

    @Transactional
    public CampaignView act(Jwt actor, UUID id, String action, String note) {
        flags.require(FLAG);
        CampaignView c = campaigns.act(actor.getSubject(), id, action, note);
        audit.record(actor, "marketing.campaign." + action, id);
        return c;
    }

    /** Not transactional: no database transaction may span provider I/O. */
    public DispatchResult dispatchPush(Jwt actor, UUID id, int batch) {
        DispatchResult r = push.dispatch(id, batch);
        audit.record(actor, "marketing.push.dispatch", id + ":" + r.sent());
        return r;
    }
}
