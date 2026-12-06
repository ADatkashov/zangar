package com.zangar.homeservices.profile;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user's own profile (display name). The subject always comes from the token. */
@RestController
@RequestMapping("/api/v1/me/profile")
class ProfileController {
    private final JdbcClient jdbc;

    ProfileController(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** displayName is null until the user sets one. */
    record ProfileView(String displayName) {}

    record ProfileInput(@NotBlank @Size(max = 60) String displayName) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ProfileView get(@AuthenticationPrincipal Jwt jwt) {
        return new ProfileView(jdbc.sql("SELECT display_name FROM user_profile WHERE subject = :s").param("s", jwt.getSubject()).query(String.class).optional().orElse(null));
    }

    /** Create or replace (idempotent). */
    @PutMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.OK)
    ProfileView put(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProfileInput in) {
        String name = in.displayName().strip();
        if (name.isEmpty()) throw new com.zangar.homeservices.web.ApiException(HttpStatus.BAD_REQUEST, "invalid_profile", "Name is required");
        jdbc.sql("INSERT INTO user_profile(subject, display_name) VALUES (:s, :n) ON CONFLICT (subject) DO UPDATE SET display_name = EXCLUDED.display_name, updated_at = current_timestamp")
                .param("s", jwt.getSubject()).param("n", name).update();
        return new ProfileView(name);
    }
}
