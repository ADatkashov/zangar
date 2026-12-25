package com.zangar.homeservices.catalog.api.client;

import com.zangar.homeservices.catalog.application.BrowseViews.ServiceItem;
import com.zangar.homeservices.catalog.application.client.FavoriteService;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** The customer's favourite services. The subject always comes from the token. */
@RestController
@RequestMapping("/api/v1")
class FavoriteController {
    private final FavoriteService favorites;

    FavoriteController(FavoriteService favorites) {
        this.favorites = favorites;
    }

    /**
     * The caller's favourite services, newest favourite first, in the same item shape as the catalog list.
     * Only active offers come back: a favourite whose service was deactivated drops out instead of opening a
     * details screen that would answer 404. The subject always comes from the token.
     */
    @GetMapping("/me/favorites")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional(readOnly = true)
    List<ServiceItem> favorites(@AuthenticationPrincipal Jwt jwt,
                                                         @RequestParam(defaultValue = "ru") String langParam) {
        return favorites.favorites(jwt.getSubject(), langParam);
    }

    /** Idempotent: marking an already favourite service again is a no-op. Only active services can be added. */
    @PutMapping("/me/favorites/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> addFavorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        favorites.add(jwt.getSubject(), serviceId);
        return ResponseEntity.noContent().build();
    }

    /** Idempotent: removing a service that is not a favourite is a no-op. */
    @DeleteMapping("/me/favorites/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> removeFavorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        favorites.remove(jwt.getSubject(), serviceId);
        return ResponseEntity.noContent().build();
    }
}
