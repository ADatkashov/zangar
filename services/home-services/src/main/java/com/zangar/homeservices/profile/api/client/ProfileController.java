package com.zangar.homeservices.profile.api.client;

import com.zangar.homeservices.profile.application.ProfileService;
import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user's own profile (display name and selected city, plus the read-only phone and avatar). The subject always comes from the token. */
@RestController
@RequestMapping("/api/v1/me/profile")
class ProfileController {
    private final ProfileService profiles;

    ProfileController(ProfileService profiles) {
        this.profiles = profiles;
    }

    record ProfileInput(@NotBlank @Size(max = 60) String displayName, @Size(max = 60) String surname) {}

    record CityInput(@NotBlank @Size(max = 40) String city) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ProfileView get(@AuthenticationPrincipal Jwt jwt) {
        return profiles.get(jwt.getSubject());
    }

    /**
     * Create or replace the display name (idempotent). The selected city is kept. A blank/absent surname
     * keeps the stored one (older clients send none); a provided surname replaces it.
     */
    @PutMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.OK)
    ProfileView put(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProfileInput in) {
        return profiles.rename(jwt.getSubject(), in.displayName(), in.surname());
    }

    /** Set the selected city (idempotent). The slug must be an active city; the display name is kept. */
    @PutMapping("/city")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.OK)
    ProfileView putCity(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CityInput in) {
        return profiles.selectCity(jwt.getSubject(), in.city());
    }
}
