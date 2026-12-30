package com.zangar.beauty.featureflags.api;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.featureflags.application.BeautyFlags;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Lets the apps hide Beauty instead of showing screens that would all answer {@code feature_disabled}. */
@RestController
@Routed(Routed.By.PRIMARY)
public class DirectionStatusController {
    private final FeatureFlagProvider flags;

    public DirectionStatusController(FeatureFlagProvider flags) {
        this.flags = flags;
    }

    public record DirectionStatus(boolean enabled) {}

    @GetMapping("/api/v1/public/status")
    @PreAuthorize("permitAll()")
    DirectionStatus status(HttpServletRequest request) {
        // Unknown is an error, not "off": the apps keep what they last knew instead of hiding Beauty.
        return new DirectionStatus(flags.state(BeautyFlags.DIRECTION, request.getHeader("Authorization"))
                .orElseThrow(() -> new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "direction_unavailable",
                        "Beauty is temporarily unavailable")));
    }
}
