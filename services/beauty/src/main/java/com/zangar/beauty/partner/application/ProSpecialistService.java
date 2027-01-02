package com.zangar.beauty.partner.application;

import com.zangar.beauty.appointment.application.SpecialistCommitments;
import com.zangar.beauty.partner.domain.MeView;
import com.zangar.beauty.partner.infrastructure.SpecialistRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Specialist self-service. The specialist is resolved from the JWT subject, never from input. */
@Service
public class ProSpecialistService {
    private final SpecialistRepository specialists;
    private final TenantAccess tenants;

    private final SpecialistCommitments commitments;

    public ProSpecialistService(SpecialistRepository specialists, TenantAccess tenants, SpecialistCommitments commitments) {
        this.commitments = commitments;
        this.specialists = specialists;
        this.tenants = tenants;
    }

    @Transactional(readOnly = true)
    public MeView me(Jwt jwt) {
        return specialists.findProfile(tenants.specialistOf(jwt).id())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked"));
    }

    @Transactional
    public void setAvailability(Jwt jwt, AvailabilityWrite body) {
        TenantAccess.SpecialistContext own = tenants.specialistOf(jwt);
        if (!body.available()) {
            commitments.requireNoUpcoming(own.partnerId(), own.id());
        }
        specialists.setOwnAvailability(own.id(), body.available());
    }
}
