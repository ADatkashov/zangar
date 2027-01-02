package com.zangar.homeservices.home.api.control;

import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.home.application.HomeContentAdminService;
import com.zangar.homeservices.home.application.HomeLayoutService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control's Home screen management. Every change needs the catalog permission. */
@RestController
@RequestMapping("/api/v1/control/home")
class ControlHomeController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";
    private static final String WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final HomeLayoutService layouts;
    private final HomeContentAdminService content;

    ControlHomeController(HomeLayoutService layouts, HomeContentAdminService content) {
        this.layouts = layouts;
        this.content = content;
    }

    @GetMapping("/sections")
    @PreAuthorize(READ)
    LayoutView layout(@RequestParam(required = false) String city) { return layouts.layout(city); }

    @PutMapping("/sections")
    @PreAuthorize(WRITE)
    LayoutView saveLayout(@AuthenticationPrincipal Jwt actor, @RequestParam(required = false) String city,
                          @Valid @RequestBody LayoutInput in) {
        return layouts.save(actor, city, in);
    }

    @DeleteMapping("/sections")
    @PreAuthorize(WRITE)
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void resetLayout(@AuthenticationPrincipal Jwt actor, @RequestParam String city) { layouts.reset(actor, city); }

    @GetMapping("/collections")
    @PreAuthorize(READ)
    List<CollectionView> collections() { return content.collections(); }

    @PostMapping("/collections")
    @PreAuthorize(WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    CollectionView createCollection(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CollectionInput in) {
        return content.createCollection(actor, in);
    }

    @PutMapping("/collections/{id}")
    @PreAuthorize(WRITE)
    CollectionView updateCollection(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody CollectionInput in) {
        return content.updateCollection(actor, id, in);
    }

    @GetMapping("/offers")
    @PreAuthorize(READ)
    List<OfferView> offers() { return content.offers(); }

    @PostMapping("/offers")
    @PreAuthorize(WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    OfferView createOffer(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody OfferInput in) {
        return content.createOffer(actor, in);
    }

    @PutMapping("/offers/{id}")
    @PreAuthorize(WRITE)
    OfferView updateOffer(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody OfferInput in) {
        return content.updateOffer(actor, id, in);
    }
}
