package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.PartnerProfileInput;
import com.zangar.homeservices.booking.Dtos.PartnerProfileView;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class PartnerProfileService {
    private final BookingAccess access;
    private final PartnerProfileRepository repo;

    PartnerProfileService(BookingAccess access, PartnerProfileRepository repo) {
        this.access = access;
        this.repo = repo;
    }

    /** The caller's own company profile; the tenant is the membership-resolved partner, never request input. */
    public PartnerProfileView partnerProfile(String subject) {
        return repo.partnerProfile(access.partner(subject)).orElseThrow(BookingAccess::notFound);
    }

    /** Replaces the editable company profile fields. Legal identity (official name, registration, sector) is never accepted here. */
    @Transactional
    public PartnerProfileView updatePartnerProfile(String subject, PartnerProfileInput body) {
        UUID partner = access.partner(subject, com.zangar.homeservices.security.Permission.PROFILE_WRITE);
        if (!repo.cityActive(body.city())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_city", "This city is unavailable");
        }
        repo.updatePartnerProfile(partner, body);
        return repo.partnerProfile(partner).orElseThrow(BookingAccess::notFound);
    }
}
