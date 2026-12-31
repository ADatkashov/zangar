package com.zangar.beauty.partner.application;

import com.zangar.beauty.partner.domain.PartnerRegistrationPolicy;
import com.zangar.beauty.partner.domain.PartnerView;
import com.zangar.beauty.partner.infrastructure.PartnerRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.web.ApiException;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The salon's own profile. */
@Service
public class BusinessPartnerService {
    private final PartnerRepository partners;
    private final TenantAccess tenants;

    private final ObjectProvider<GlobalEvents> global;

    public BusinessPartnerService(PartnerRepository partners, TenantAccess tenants,
                                  ObjectProvider<GlobalEvents> global) {
        this.global = global;
        this.partners = partners;
        this.tenants = tenants;
    }

    @Transactional
    public PartnerView update(Jwt jwt, PartnerProfileWrite body) {
        PartnerRegistrationPolicy.requireCompleteLocation(body.latitude(), body.longitude());
        UUID id = tenants.partnerOf(jwt).id();
        partners.updateProfile(id, body.name().strip(), body.addressText(), body.latitude(), body.longitude());
        global.ifAvailable(events -> events.partnerChanged(id));
        return me(jwt);
    }

    @Transactional(readOnly = true)
    public PartnerView me(Jwt jwt) {
        return partners.find(tenants.partnerOf(jwt).id())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_partner", "No active partner account is linked"));
    }
}
