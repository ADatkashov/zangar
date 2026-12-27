package com.zangar.homeservices.tracking.api.client;

import com.zangar.homeservices.tracking.application.LocationViews;
import com.zangar.homeservices.tracking.application.client.ClientLocationService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ClientLocationController {
    private final ClientLocationService locations;

    ClientLocationController(ClientLocationService locations) { this.locations = locations; }

    @GetMapping("/api/v1/booking-requests/{id}/master-location")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    LocationViews.LocationView location(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return locations.location(jwt.getSubject(), id);
    }
}
