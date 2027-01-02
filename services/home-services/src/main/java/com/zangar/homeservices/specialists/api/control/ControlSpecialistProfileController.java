package com.zangar.homeservices.specialists.api.control;

import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ActiveInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.Profile;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ProfileInput;
import com.zangar.homeservices.specialists.application.control.ControlSpecialistProfileService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** One specialist's file (028). */
@RestController
@RequestMapping("/api/v1")
class ControlSpecialistProfileController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlSpecialistProfileService profiles;

    ControlSpecialistProfileController(ControlSpecialistProfileService profiles) {
        this.profiles = profiles;
    }

    @GetMapping("/control/specialists/{id}/profile")
    @PreAuthorize(ORDERS_READ)
    Profile profile(@PathVariable UUID id) {
        return profiles.profile(id);
    }

    @PutMapping("/control/specialists/{id}/profile")
    @PreAuthorize(CATALOG_WRITE)
    Profile edit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ProfileInput body) {
        return profiles.edit(actor, id, body);
    }

    @PutMapping("/control/specialists/{id}/active")
    @PreAuthorize(CATALOG_WRITE)
    Profile setActive(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ActiveInput body) {
        return profiles.setActive(actor, id, body.active());
    }
}
