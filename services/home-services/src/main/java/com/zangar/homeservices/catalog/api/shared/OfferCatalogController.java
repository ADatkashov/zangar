package com.zangar.homeservices.catalog.api.shared;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferCatalogService;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.*;

/** Public catalog of offers and categories. */
@RestController
@RequestMapping("/api/v1")
class OfferCatalogController {
    private final OfferCatalogService service;

    OfferCatalogController(OfferCatalogService service) {
        this.service = service;
    }

    @GetMapping("/services")
    List<ServiceView> services(@RequestParam(defaultValue = Defaults.CITY) String city, @RequestParam(required = false) UUID category) {
        return service.services(city.strip().toLowerCase(), category);
    }

    @GetMapping("/categories")
    List<CategoryView> categories() { return service.categories(); }

    @GetMapping("/services/{id}")
    ServiceView service(@PathVariable UUID id, org.springframework.security.core.Authentication auth) {
        boolean business = auth != null && auth.getAuthorities().stream().anyMatch(a -> "ROLE_business".equals(a.getAuthority()));
        return service.viewService(id, !business);
    }
}
