package com.zangar.homeservices.catalog.api.business;

import com.zangar.homeservices.catalog.application.OfferDtos.CreateOffer;
import com.zangar.homeservices.catalog.application.OfferDtos.UpdateOffer;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferCatalogService;
import com.zangar.homeservices.catalog.application.business.PartnerOfferService;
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

/** The company's own offers. */
@RestController
@RequestMapping("/api/v1")
class BusinessOfferController {
    private final PartnerOfferService offers;
    private final OfferCatalogService catalog;

    BusinessOfferController(PartnerOfferService offers, OfferCatalogService catalog) {
        this.offers = offers;
        this.catalog = catalog;
    }

    @GetMapping("/partner/categories")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<CategoryView> partnerCategories() { return catalog.categories(); }

    @GetMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ServiceView> partnerServices(@AuthenticationPrincipal Jwt jwt) { return offers.partnerOffers(jwt.getSubject()); }

    @PostMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ServiceView> createService(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateOffer body) {
        ServiceView v = offers.createOffer(jwt.getSubject(), body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/services/" + v.id())).body(v);
    }

    @PostMapping("/partner/services/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView deactivateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return offers.deactivateOffer(jwt.getSubject(), id); }

    @PutMapping("/partner/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView updateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateOffer body) { return offers.updateOffer(jwt.getSubject(), id, body); }

    @PostMapping("/partner/services/{id}/activate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView activateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return offers.activateOffer(jwt.getSubject(), id); }
}
