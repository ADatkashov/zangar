package com.zangar.homeservices.geo.api.control;

import com.zangar.homeservices.geo.application.control.ControlGeoCoverageService;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.*;
import com.zangar.homeservices.geo.application.control.ControlGeoService;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control geography: districts (101), service zones (099, 100) and district coverage (101). */
@RestController
@RequestMapping("/api/v1/control/geo")
class ControlGeoController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final ControlGeoService geo;
    private final ControlGeoCoverageService coverage;

    ControlGeoController(ControlGeoService geo, ControlGeoCoverageService coverage) {
        this.geo = geo;
        this.coverage = coverage;
    }

    @GetMapping("/districts")
    @PreAuthorize(ORDERS_READ)
    List<District> districts(@RequestParam(required = false) String city) {
        return geo.districts(city);
    }

    @PostMapping("/districts")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<District> createDistrict(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody DistrictInput body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(geo.createDistrict(actor, body));
    }

    @PutMapping("/districts/{id}")
    @PreAuthorize(CATALOG_WRITE)
    District updateDistrict(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody DistrictInput body) {
        return geo.updateDistrict(actor, id, body);
    }

    @GetMapping("/zones")
    @PreAuthorize(ORDERS_READ)
    ZonePage zones(@RequestParam(required = false) String city, @RequestParam(required = false) String status,
                   @RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "20") int limit,
                   @RequestParam(defaultValue = "0") int offset) {
        return geo.zones(city, status, q, limit, offset);
    }

    @PostMapping("/zones")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Zone> createZone(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ZoneInput body) {
        Zone z = geo.createZone(actor, body);
        return ResponseEntity.created(URI.create("/api/v1/control/geo/zones/" + z.id())).body(z);
    }

    @GetMapping("/zones/{id}")
    @PreAuthorize(ORDERS_READ)
    Zone zone(@PathVariable UUID id) {
        return geo.getZone(id);
    }

    @PutMapping("/zones/{id}")
    @PreAuthorize(CATALOG_WRITE)
    Zone updateZone(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ZoneInput body) {
        return geo.updateZone(actor, id, body);
    }

    @GetMapping("/coverage")
    @PreAuthorize(ORDERS_READ)
    Coverage coverage(@RequestParam String city, @RequestParam(defaultValue = "30") int days, @RequestParam(defaultValue = "") String q,
                      @RequestParam(required = false) Boolean covered, @RequestParam(defaultValue = "50") int limit,
                      @RequestParam(defaultValue = "0") int offset) {
        return coverage.coverage(city, days, q, covered, limit, offset);
    }
}
