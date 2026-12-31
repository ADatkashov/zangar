package com.zangar.beauty.promo.application;

import com.zangar.beauty.promo.domain.PromoQuote;
import com.zangar.beauty.promo.domain.PromoRejection;
import com.zangar.beauty.promo.infrastructure.PromoAttemptRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import java.util.function.Supplier;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Codes typed by a client. Rejections become stable 422 codes, are recorded, and repeated failures are rate limited. Not
 * transactional on purpose: a rejection must be recorded although the attempt was rolled back.
 */
@Service
public class PromoCodeEntryService {
    static final int MAX_FAILED_ATTEMPTS = 10;
    static final Duration ATTEMPT_WINDOW = Duration.ofMinutes(10);

    private final PromoService promos;
    private final PromoSwitch feature;
    private final PromoAttemptRepository attempts;
    private final Clock clock;

    PromoCodeEntryService(PromoService promos, PromoSwitch feature, PromoAttemptRepository attempts, Clock clock) {
        this.promos = promos;
        this.feature = feature;
        this.attempts = attempts;
        this.clock = clock;
    }

    public PromoQuote quote(String authorization, String consumer, String code, List<UUID> serviceIds) {
        return guarded(authorization, consumer, () -> promos.quote(consumer, code, serviceIds));
    }

    public PromoQuote apply(String authorization, String consumer, UUID appointmentId, String code) {
        return guarded(authorization, consumer, () -> promos.apply(consumer, appointmentId, code));
    }

    private PromoQuote guarded(String authorization, String consumer, Supplier<PromoQuote> action) {
        feature.require(authorization);
        if (attempts.recent(consumer, clock.instant().minus(ATTEMPT_WINDOW)) >= MAX_FAILED_ATTEMPTS) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "promo_rate_limited", "Too many attempts, try again later");
        }
        try {
            return action.get();
        } catch (PromoRejection rejection) {
            attempts.record(consumer, rejection.code(), clock.instant());
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "promo_" + rejection.code(), rejection.getMessage());
        }
    }
}
