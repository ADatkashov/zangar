package com.zangar.homeservices.home.api.client;

import com.zangar.homeservices.home.application.HomeService;
import com.zangar.homeservices.home.application.HomeViews.Master;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** What the customer's Home remembers: viewing history ("recently viewed") and marked masters. */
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

    @GetMapping("/me/favorite-masters")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<Master> favoriteMasters(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "ru") String lang,
                                 @RequestParam(required = false) String city) {
        return home.favoriteMasters(jwt.getSubject(), lang, city);
    }

    @PutMapping("/me/catalog/masters/{id}/favorite")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> favorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        home.favoriteMaster(jwt.getSubject(), id, true);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/me/catalog/masters/{id}/favorite")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> unfavorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        home.favoriteMaster(jwt.getSubject(), id, false);
        return ResponseEntity.noContent().build();
    }
}
