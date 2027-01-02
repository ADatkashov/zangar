package com.zangar.featureflags.flags.api.control;

import java.util.List;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.featureflags.flags.application.FeatureFlagService;
import com.zangar.featureflags.flags.application.FlagWrite;
import com.zangar.featureflags.flags.domain.FlagView;

@RestController
public class ControlFeatureFlagController {
    private final FeatureFlagService flags;

    ControlFeatureFlagController(FeatureFlagService flags) {
        this.flags = flags;
    }

    @GetMapping("/api/v1/control/feature-flags")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<FlagView> list() {
        return flags.list();
    }

    @PutMapping("/api/v1/control/feature-flags/{key}")
    @PreAuthorize("hasAuthority('ROLE_control') and @flagWriters.allows(authentication)")
    FlagView setEnabled(@PathVariable String key, @Valid @RequestBody FlagWrite body,
                        @AuthenticationPrincipal Jwt jwt) {
        return flags.setEnabled(key, body.enabled(), jwt.getSubject());
    }
}
