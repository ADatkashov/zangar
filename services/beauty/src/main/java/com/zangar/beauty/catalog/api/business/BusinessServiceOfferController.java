package com.zangar.beauty.catalog.api.business;

import com.zangar.beauty.catalog.application.ServiceOfferService;
import com.zangar.beauty.catalog.domain.ServiceView;
import com.zangar.beauty.catalog.domain.ServiceWrite;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessServiceOfferController {
    private final ServiceOfferService offers;

    public BusinessServiceOfferController(ServiceOfferService offers) {
        this.offers = offers;
    }

    @GetMapping("/api/v1/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<ServiceView> services(@AuthenticationPrincipal Jwt jwt) {
        return offers.services(jwt);
    }

    @PostMapping("/api/v1/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<ServiceView> createService(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ServiceWrite body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(offers.create(jwt, body));
    }

    @PutMapping("/api/v1/partner/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ServiceView updateService(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ServiceWrite body) {
        return offers.update(jwt, id, body);
    }
}
