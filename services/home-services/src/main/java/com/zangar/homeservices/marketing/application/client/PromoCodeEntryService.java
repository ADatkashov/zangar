package com.zangar.homeservices.marketing.application.client;

import com.zangar.homeservices.web.ApiException;
import java.util.Map;
import java.util.UUID;
import java.util.function.Supplier;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.PromoModels.Quote;
import com.zangar.homeservices.marketing.application.PromoService;
import com.zangar.homeservices.marketing.application.ReferralService;
import com.zangar.homeservices.marketing.domain.PromoEligibility;
import com.zangar.homeservices.marketing.domain.PromoRejection;

/**
 * Codes typed by a customer (promo and referral). Rejections become stable 422 codes, are recorded, and repeated failures
 * are rate limited. Not transactional on purpose: a rejection must be recorded even though the attempt was rolled back.
 */
@Service
public class PromoCodeEntryService {
    static final int MAX_FAILED_ATTEMPTS = 10;
    static final int ATTEMPT_WINDOW_MINUTES = 10;

    private final PromoService promos;
    private final ReferralService referrals;
    private final MarketingFlags flags;
    private final MarketingEventService events;

    PromoCodeEntryService(PromoService promos, ReferralService referrals, MarketingFlags flags, MarketingEventService events) {
        this.promos = promos;
        this.referrals = referrals;
        this.flags = flags;
        this.events = events;
    }

    /** Previews a code for a service at checkout (no state change). */
    public Quote quote(String subject, String code, UUID serviceId) {
        if (serviceId == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "service_required", "A service is required");
        }
        return guardedPromo(subject, () -> promos.quoteForOffer(subject, code, serviceId));
    }

    /** Applies the code to the customer's own order; idempotent per order (the key is stored for traceability). */
    public Quote apply(String subject, UUID orderId, String code, String idempotencyKey) {
        String idem = idempotencyKey == null || idempotencyKey.isBlank() ? null
                : idempotencyKey.substring(0, Math.min(idempotencyKey.length(), 128));
        Quote q = guardedPromo(subject, () -> promos.reserve(subject, orderId, code, idem));
        events.record("promo_code_applied", "applied:" + orderId, subject, PromoEligibility.SERVICE_ID, null, null,
                Map.of("promo", q.code(), "discount_tenge", q.discountTenge()));
        return q;
    }

    public void release(String subject, UUID orderId) {
        promos.release(subject, orderId);
    }

    public void attachReferral(String subject, String code) {
        limitAttempts(subject);
        recordingRejections(subject, "", () -> {
            referrals.attach(subject, code);
            return null;
        });
    }

    private <T> T guardedPromo(String subject, Supplier<T> action) {
        flags.require("marketing.promo_codes");
        limitAttempts(subject);
        return recordingRejections(subject, "promo_", action);
    }

    private void limitAttempts(String subject) {
        if (events.recentCount("promo_code_rejected", subject, ATTEMPT_WINDOW_MINUTES) >= MAX_FAILED_ATTEMPTS) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "promo_rate_limited", "Too many attempts, try again later");
        }
    }

    private <T> T recordingRejections(String subject, String codePrefix, Supplier<T> action) {
        try {
            return action.get();
        } catch (PromoRejection r) {
            events.record("promo_code_rejected", "rejected:" + UUID.randomUUID(), subject, PromoEligibility.SERVICE_ID, null, null, Map.of("reason", r.code()));
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, codePrefix + r.code(), r.getMessage());
        }
    }
}
