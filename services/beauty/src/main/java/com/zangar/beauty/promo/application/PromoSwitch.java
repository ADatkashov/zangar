package com.zangar.beauty.promo.application;

import com.zangar.beauty.featureflags.application.BeautyFlags;
import com.zangar.beauty.featureflags.application.FeatureFlagProvider;
import com.zangar.beauty.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** The `beauty.promo_codes` platform flag; unknown or unreachable means off. */
@Component
public class PromoSwitch {
    private final FeatureFlagProvider flags;

    PromoSwitch(FeatureFlagProvider flags) {
        this.flags = flags;
    }

    public boolean enabled(String authorization) {
        return flags.isEnabled(BeautyFlags.PROMO_CODES, authorization);
    }

    void require(String authorization) {
        if (!enabled(authorization)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "feature_disabled", "Promo codes are not available");
        }
    }
}
