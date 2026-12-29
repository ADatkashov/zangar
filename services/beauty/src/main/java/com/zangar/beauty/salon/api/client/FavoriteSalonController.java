package com.zangar.beauty.salon.api.client;

import com.zangar.beauty.shared.Merged;
import java.util.Comparator;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.salon.application.FavoriteSalonService;
import com.zangar.beauty.salon.domain.SalonCard;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.SALON)
public class FavoriteSalonController {
    private final Shards shards;
    private final FavoriteSalonService favorites;

    public FavoriteSalonController(FavoriteSalonService favorites, Shards shards) {
        this.shards = shards;
        this.favorites = favorites;
    }

    @GetMapping("/api/v1/consumer/favorites/salons")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<SalonCard> list(@AuthenticationPrincipal Jwt jwt) {
        if (!shards.several()) {
            return favorites.list(jwt.getSubject());
        }
        return Merged.list(shards, FavoriteSalonService.LIST_LIMIT,
                Comparator.comparing(FavoriteSalonService.Favorite::addedAt, Comparator.reverseOrder())
                        .thenComparing(f -> f.salon().id().toString()),
                () -> favorites.dated(jwt.getSubject())).stream().map(FavoriteSalonService.Favorite::salon).toList();
    }

    @PutMapping("/api/v1/consumer/favorites/salons/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void add(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        favorites.add(jwt.getSubject(), id);
    }

    @DeleteMapping("/api/v1/consumer/favorites/salons/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        favorites.remove(jwt.getSubject(), id);
    }
}
