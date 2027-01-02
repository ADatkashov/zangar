package com.zangar.homeservices.geo.api.control;

import com.zangar.homeservices.geo.application.control.CityAdminModels.CityAdminView;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityCreate;
import com.zangar.homeservices.geo.application.control.CityAdminModels.CityInput;
import com.zangar.homeservices.geo.application.control.CityAdminService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Control geography directory and transactional updates (097–098). */
@RestController
@RequestMapping("/api/v1")
class AdminGeoController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final CityAdminService cities;

    AdminGeoController(CityAdminService cities) {
        this.cities = cities;
    }

    @GetMapping("/control/cities")
    @PreAuthorize(ORDERS_READ)
    List<CityAdminView> cities() {
        return cities.cities();
    }

    @PostMapping("/control/cities")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize(CATALOG_WRITE)
    CityAdminView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CityCreate in) {
        return cities.create(actor, in);
    }

    @PutMapping("/control/cities/{slug}")
    @PreAuthorize(CATALOG_WRITE)
    CityAdminView update(@AuthenticationPrincipal Jwt actor, @PathVariable String slug, @Valid @RequestBody CityInput in) {
        return cities.update(actor, slug, in);
    }
}
