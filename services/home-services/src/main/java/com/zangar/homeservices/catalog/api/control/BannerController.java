package com.zangar.homeservices.catalog.api.control;

import com.zangar.homeservices.catalog.application.BannerViews.*;
import com.zangar.homeservices.catalog.application.control.BannerService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control CRUD for Home banners (slots 083-084); the image upload is a separate two-step endpoint. */
@RestController
@RequestMapping("/api/v1")
class BannerController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final BannerService service;

    BannerController(BannerService service) {
        this.service = service;
    }

    @GetMapping("/control/banners")
    @PreAuthorize(MARKETING_READ)
    List<BannerView> list() {
        return service.list();
    }

    @PostMapping("/control/banners")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    BannerView create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody BannerInput in) {
        return service.create(actor, in);
    }

    @PutMapping("/control/banners/{id}")
    @PreAuthorize(MARKETING_WRITE)
    BannerView update(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody BannerInput in) {
        return service.update(actor, id, in);
    }
}
