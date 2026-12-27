package com.zangar.homeservices.tracking.api.control;

import com.zangar.homeservices.tracking.application.LocationViews;
import com.zangar.homeservices.tracking.application.control.ControlLocationService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ControlLocationController {
    private final ControlLocationService locations;

    ControlLocationController(ControlLocationService locations) { this.locations = locations; }

    @GetMapping("/api/v1/control/orders/{id}/master-location")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')")
    LocationViews.LocationView location(@PathVariable UUID id) {
        return locations.location(id);
    }
}
