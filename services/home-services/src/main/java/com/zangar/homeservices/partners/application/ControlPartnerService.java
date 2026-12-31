package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.partners.application.PartnerDtos.ControlPartnerView;
import com.zangar.homeservices.partners.application.PartnerDtos.CreatePartner;
import com.zangar.homeservices.partners.application.PartnerDtos.Entry;
import com.zangar.homeservices.partners.application.PartnerDtos.PartnerView;
import com.zangar.homeservices.partners.infrastructure.PartnerAuditRepository;
import com.zangar.homeservices.partners.infrastructure.PartnerRepository;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's view of the business tenants. */
@Service
public class ControlPartnerService {
    private final PartnerRepository partners;
    private final PartnerAuditRepository audit;

    private final GlobalSync global;
    private final ControlEventLog events;

    ControlPartnerService(PartnerRepository partners, PartnerAuditRepository audit, GlobalSync global,
            ControlEventLog events) {
        this.global = global;
        this.events = events;
        this.partners = partners;
        this.audit = audit;
    }

    @Transactional
    public PartnerView createPartner(Jwt actor, CreatePartner req) {
        try {
            UUID id = partners.createPartner(req.name().strip(), req.memberSubject().strip());
            global.changed(GlobalSync.Record.COMPANY, id);
            events.record(actor, "partner.created", id);
            return new PartnerView(id, req.name().strip());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_linked", "The subject already belongs to a partner");
        }
    }

    public List<ControlPartnerView> controlPartners() { return partners.controlPartners(); }

    public boolean exists(UUID partnerId) { return partners.partnerExists(partnerId); }

    /** Membership changes of one business (ADR 015), newest first, at most 500. */
    public List<Entry> memberAudit(UUID partnerId, int limit) {
        return audit.entries(partnerId, Math.max(1, Math.min(limit, 500)));
    }
}
