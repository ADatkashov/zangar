package com.zangar.beauty.partner.application;

import com.zangar.beauty.operators.application.ControlAuditLog;
import com.zangar.beauty.partner.domain.PartnerRegistrationPolicy;
import com.zangar.beauty.partner.domain.PartnerView;
import com.zangar.beauty.partner.infrastructure.PartnerRepository;
import com.zangar.beauty.web.ApiException;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control-only registration of salon tenants. */
@Service
public class ControlPartnerService {
    private final PartnerRepository partners;
    private final ControlAuditLog audit;

    public ControlPartnerService(PartnerRepository partners, ControlAuditLog audit) {
        this.partners = partners;
        this.audit = audit;
    }

    @Transactional
    public PartnerView create(Jwt actor, PartnerCreate body) {
        PartnerRegistrationPolicy.requireCompleteLocation(body.latitude(), body.longitude());
        String timezone = PartnerRegistrationPolicy.timezoneOrDefault(body.timezone());
        if (partners.memberExists(body.memberSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "partner_member_exists", "Partner member already exists");
        }
        UUID id = UUID.randomUUID();
        partners.insert(id, body.name().strip(), body.city(), body.addressText(), body.latitude(), body.longitude(), timezone);
        partners.addMember(body.memberSubject(), id);
        audit.record(actor, "partner.created", "partner", id, null, Map.of("city", body.city()), null);
        return view(id);
    }

    private PartnerView view(UUID id) {
        return partners.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
    }
}
