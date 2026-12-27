package com.zangar.homeservices.tracking.api.business;

import com.zangar.homeservices.tracking.application.LocationViews;
import com.zangar.homeservices.tracking.application.business.BusinessLocationService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

@RestController
class BusinessLocationController {
    private final BusinessLocationService locations;

    BusinessLocationController(BusinessLocationService locations) { this.locations = locations; }

    @GetMapping("/api/v1/partner/booking-requests/{id}/master-location")
    @PreAuthorize("hasAuthority('ROLE_business')")
    LocationViews.LocationView location(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return locations.location(jwt.getSubject(), id);
    }
}
