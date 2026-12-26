package com.zangar.homeservices.home.api.client;

import com.zangar.homeservices.home.application.HomeService;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's viewing history, behind the "recently viewed" block. */
@RestController
@RequestMapping("/api/v1")
class ServiceViewController {
    private final HomeService home;

    ServiceViewController(HomeService home) {
        this.home = home;
    }

    @PostMapping("/me/catalog/services/{serviceId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> viewed(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        home.viewed(jwt.getSubject(), serviceId);
        return ResponseEntity.noContent().build();
    }
}
