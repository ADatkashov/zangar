package com.zangar.homeservices.partners.application;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.media.application.SealedUploads;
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

    private final SealedUploads uploads;

    public PartnerProfileService(PartnerAccess access, PartnerProfileRepository repo, GlobalSync global, SealedUploads uploads) {
        this.uploads = uploads;
        this.global = global;
        this.access = access;
        this.repo = repo;
    }

    /**
     * The caller's own company profile; the tenant is the membership-resolved partner, never request input. Every member
     * needs the company's name, city, sector and status; the legal name and contact details only go to roles with
     * PROFILE_READ (ADR 015).
     */
    public PartnerProfileView partnerProfile(String subject) {
        var member = access.membership(subject);
        var profile = repo.partnerProfile(member.partnerId()).orElseThrow(PartnerProfileService::notFound);
        if (PartnerAccess.allows(member.role(), Permission.PROFILE_READ)) return profile;
        return new PartnerProfileView(profile.tradeName(), null, profile.city(), profile.sector(), null, null, null, null,
                profile.status(), profile.hasLogo());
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

    /** Records an uploaded logo; the replaced object is removed once the change is committed. */
    @Transactional
    public void setLogo(String subject, String key) {
        String previous = repo.replaceLogo(access.require(subject, Permission.PROFILE_WRITE), key);
        if (previous != null && !previous.equals(key)) AfterCommit.run(() -> uploads.forget(previous));
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "booking_not_found", "Booking request not found");
    }
}
