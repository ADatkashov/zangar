package com.zangar.beauty.partner.application;

import com.zangar.beauty.partner.domain.SpecialistView;
import com.zangar.beauty.partner.infrastructure.SpecialistRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Business management of the salon's specialists. */
@Service
public class BusinessSpecialistService {
    private final SpecialistRepository specialists;
    private final TenantAccess tenants;

    public BusinessSpecialistService(SpecialistRepository specialists, TenantAccess tenants) {
        this.specialists = specialists;
        this.tenants = tenants;
    }

    @Transactional(readOnly = true)
    public List<SpecialistView> specialists(Jwt jwt) {
        return specialists.listByPartner(tenants.partnerOf(jwt).id());
    }

    @Transactional
    public SpecialistView create(Jwt jwt, SpecialistWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        UUID id = UUID.randomUUID();
        specialists.insert(id, partner.id(), body.name().strip());
        return specialists.findByPartner(partner.id(), id).orElseThrow(BusinessSpecialistService::notFound);
    }

    @Transactional
    public void setAvailability(Jwt jwt, UUID id, AvailabilityWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        if (specialists.setAvailability(partner.id(), id, body.available()) == 0) {
            throw notFound();
        }
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
    }
}
