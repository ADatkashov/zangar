package com.zangar.featureflags.flags.api.shared;

import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.featureflags.flags.application.FeatureFlagService;
import com.zangar.featureflags.flags.domain.FlagState;

@RestController
public class FeatureFlagController {
    private final FeatureFlagService flags;

    FeatureFlagController(FeatureFlagService flags) {
        this.flags = flags;
    }

    /** Evaluation for any authenticated platform token. Unknown keys are disabled (fail closed). */
    @GetMapping("/api/v1/feature-flags/{key}")
    @PreAuthorize("isAuthenticated()")
    FlagState evaluate(@PathVariable String key) {
        return flags.evaluate(key);
    }
}
