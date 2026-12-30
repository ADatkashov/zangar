package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.partners.application.PartnerDtos.PartnerProfileInput;
import com.zangar.homeservices.partners.application.PartnerDtos.PartnerProfileView;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.partners.infrastructure.PartnerProfileRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PartnerProfileService {
    private final PartnerAccess access;
    private final PartnerProfileRepository repo;

    private final GlobalSync global;

    public PartnerProfileService(PartnerAccess access, PartnerProfileRepository repo, GlobalSync global) {
        this.global = global;
        this.access = access;
        this.repo = repo;
    }

    /** The caller's own company profile; the tenant is the membership-resolved partner, never request input. */
    public PartnerProfileView partnerProfile(String subject) {
        return repo.partnerProfile(access.linkedPartner(subject)).orElseThrow(PartnerProfileService::notFound);
    }

    /** Replaces the editable company profile fields. Legal identity (official name, registration, sector) is never accepted here. */
    @Transactional
    public PartnerProfileView updatePartnerProfile(String subject, PartnerProfileInput body) {
        UUID partner = access.require(subject, Permission.PROFILE_WRITE);
        if (!repo.cityActive(body.city())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_city", "This city is unavailable");
        }
        repo.updatePartnerProfile(partner, body);
        global.changed(GlobalSync.Record.COMPANY, partner);
        return repo.partnerProfile(partner).orElseThrow(PartnerProfileService::notFound);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }
}
