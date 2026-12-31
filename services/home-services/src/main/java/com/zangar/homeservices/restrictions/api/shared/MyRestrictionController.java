package com.zangar.homeservices.restrictions.api.shared;

import com.zangar.homeservices.restrictions.application.RestrictionDtos.*;
import com.zangar.homeservices.restrictions.application.RestrictionService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The restricted person's own restrictions and appeal. Stays reachable while restricted. */
@RestController
@RequestMapping("/api/v1/me/restrictions")
class MyRestrictionController {
    private static final String PARTY = "hasAnyAuthority('ROLE_consumer', 'ROLE_pro')";

    private final RestrictionService restrictions;

    MyRestrictionController(RestrictionService restrictions) {
        this.restrictions = restrictions;
    }

    @GetMapping
    @PreAuthorize(PARTY)
    List<MyRestriction> mine(@AuthenticationPrincipal Jwt jwt) {
        return restrictions.mine(jwt.getSubject());
    }

    @PostMapping("/{id}/appeal")
    @PreAuthorize(PARTY)
    @ResponseStatus(HttpStatus.CREATED)
    MyRestriction appeal(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody NewAppeal body) {
        return restrictions.appeal(jwt.getSubject(), id, body);
    }
}
