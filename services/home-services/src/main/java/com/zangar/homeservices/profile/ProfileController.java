package com.zangar.homeservices.profile;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user's own profile (display name and selected city). The subject always comes from the token. */
@RestController
@RequestMapping("/api/v1/me/profile")
class ProfileController {
    private final JdbcClient jdbc;

    ProfileController(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** displayName is null until the user sets one; surname is optional; city falls back to the default city (almaty). */
    record ProfileView(String displayName, String surname, String city) {}

    record ProfileInput(@NotBlank @Size(max = 60) String displayName, @Size(max = 60) String surname) {}

    record CityInput(@NotBlank @Size(max = 40) String city) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ProfileView get(@AuthenticationPrincipal Jwt jwt) {
        return jdbc.sql("SELECT display_name, surname, COALESCE(city, 'almaty') FROM user_profile WHERE subject = :s")
                .param("s", jwt.getSubject())
                .query((rs, n) -> new ProfileView(rs.getString(1), rs.getString(2), rs.getString(3)))
                .optional().orElseGet(() -> new ProfileView(null, null, "almaty"));
    }

    /**
     * Create or replace the display name (idempotent). The selected city is kept. A blank/absent surname
     * keeps the stored one (older clients send none); a provided surname replaces it.
     */
    @PutMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.OK)
    ProfileView put(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ProfileInput in) {
        String name = in.displayName().strip();
        if (name.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_profile", "Name is required");
        String surname = in.surname() == null || in.surname().isBlank() ? null : in.surname().strip();
        if (surname == null) {
            surname = jdbc.sql("SELECT surname FROM user_profile WHERE subject = :s")
                    .param("s", jwt.getSubject()).query(String.class).optional().orElse(null);
        }
        jdbc.sql("INSERT INTO user_profile(subject, display_name, surname) VALUES (:s, :n, :sn) ON CONFLICT (subject) DO UPDATE SET display_name = EXCLUDED.display_name, surname = EXCLUDED.surname, updated_at = current_timestamp")
                .param("s", jwt.getSubject()).param("n", name).param("sn", surname).update();
        String city = jdbc.sql("SELECT COALESCE(city, 'almaty') FROM user_profile WHERE subject = :s")
                .param("s", jwt.getSubject()).query(String.class).optional().orElse("almaty");
        return new ProfileView(name, surname, city);
    }

    /** Set the selected city (idempotent). The slug must be an active city; the display name is kept. */
    @PutMapping("/city")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.OK)
    ProfileView putCity(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CityInput in) {
        String slug = in.city().strip().toLowerCase();
        boolean known = jdbc.sql("SELECT 1 FROM city WHERE slug = :c AND active")
                .param("c", slug).query(Integer.class).optional().isPresent();
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        jdbc.sql("INSERT INTO user_profile(subject, city) VALUES (:s, :c) ON CONFLICT (subject) DO UPDATE SET city = EXCLUDED.city, updated_at = current_timestamp")
                .param("s", jwt.getSubject()).param("c", slug).update();
        var existing = jdbc.sql("SELECT display_name, surname FROM user_profile WHERE subject = :s")
                .param("s", jwt.getSubject())
                .query((rs, n) -> new String[]{rs.getString(1), rs.getString(2)}).optional().orElse(new String[]{null, null});
        return new ProfileView(existing[0], existing[1], slug);
    }
}
