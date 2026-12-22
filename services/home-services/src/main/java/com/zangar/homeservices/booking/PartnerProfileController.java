package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.PartnerProfileInput;
import com.zangar.homeservices.booking.Dtos.PartnerProfileView;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class PartnerProfileController {
    private final PartnerProfileService service;

    PartnerProfileController(PartnerProfileService service) {
        this.service = service;
    }

    @GetMapping("/partner/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerProfileView partnerProfile(@AuthenticationPrincipal Jwt jwt) {
        return service.partnerProfile(jwt.getSubject());
    }

    @PutMapping("/partner/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerProfileView updatePartnerProfile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerProfileInput body) {
        return service.updatePartnerProfile(jwt.getSubject(), body);
    }
}
