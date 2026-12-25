package com.zangar.homeservices.profile.api.client;

import com.zangar.homeservices.profile.application.AvatarService;
import com.zangar.homeservices.profile.application.ProfileViews.ProfileView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user's avatar: reserve, PUT the bytes to storage, confirm. The same flow as review photos. */
@RestController
@RequestMapping("/api/v1/me/profile/avatar")
public class AvatarController {
    private final AvatarService service;

    AvatarController(AvatarService service) { this.service = service; }

    public record AvatarInput(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                       @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record AvatarUpload(UUID id, String uploadUrl, String expiresAt) {}

    @PostMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.CREATED)
    AvatarUpload request(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvatarInput in) {
        return service.request(jwt.getSubject(), in);
    }

    @PostMapping("/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ProfileView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.confirm(jwt.getSubject(), id);
    }

    @DeleteMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void delete(@AuthenticationPrincipal Jwt jwt) {
        service.delete(jwt.getSubject());
    }
}
