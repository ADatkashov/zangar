package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.UUID;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.PromoCodeService;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;

/** Control's promo code management: feature gate, the promo use case and the audit record in one transaction. */
@Service
public class PromoAdminService {
    private static final String FLAG = "marketing.promo_codes";

    private final PromoCodeService promos;
    private final PromoEditService edits;
    private final MarketingFlags flags;
    private final MarketingAuditService audit;

    PromoAdminService(PromoCodeService promos, PromoEditService edits, MarketingFlags flags, MarketingAuditService audit) {
        this.promos = promos;
        this.edits = edits;
        this.flags = flags;
        this.audit = audit;
    }

    public List<PromoView> list() {
        flags.require(FLAG);
        return promos.list(null);
    }

    public PromoView get(UUID id) {
        flags.require(FLAG);
        return promos.view(id);
    }

    public List<RedemptionView> redemptions(UUID id) {
        flags.require(FLAG);
        promos.view(id);
        return promos.redemptions(id, null);
    }

    @Transactional
    public PromoView create(Jwt actor, PromoInput in) {
        flags.require(FLAG);
        PromoView p = promos.create(actor.getSubject(), in);
        audit.record(actor, "marketing.promo.create", p.id());
        return p;
    }

    @Transactional
    public PromoView deactivate(Jwt actor, UUID id) {
        flags.require(FLAG);
        PromoView p = promos.deactivate(id, null);
        audit.record(actor, "marketing.promo.deactivate", id);
        return p;
    }

    @Transactional
    public PromoView edit(Jwt actor, UUID id, PromoEditService.Edit edit) {
        flags.require(FLAG);
        PromoView p = edits.edit(id, edit);
        audit.record(actor, "marketing.promo.update", id);
        return p;
    }

    @Transactional
    public PromoView activate(Jwt actor, UUID id) {
        flags.require(FLAG);
        PromoView p = edits.activate(id);
        audit.record(actor, "marketing.promo.activate", id);
        return p;
    }
}
