package com.zangar.homeservices.marketing.api.client;

import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.PromoService;
import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Consumer promo and event endpoints. The client only sends a code or an event name: price, discount and eligibility are
 * always computed on the server. Rejections are returned as 422 with a stable {@code promo_*} code the app localises.
 */
@RestController
@RequestMapping("/api/v1/me/marketing")
class MarketingConsumerController {
    static final int MAX_FAILED_ATTEMPTS = 10;
    static final int ATTEMPT_WINDOW_MINUTES = 10;

    record QuoteRequest(@NotBlank @Size(max = 40) String code, UUID serviceId) {}

    record ApplyRequest(@NotBlank @Size(max = 40) String code) {}

    record EventRequest(@NotBlank @Size(max = 60) String name, @NotBlank @Size(max = 120) String dedupeKey,
                        @Size(max = 40) String service, @Size(max = 40) String city, UUID campaignId, Map<String, Object> props) {}

    private final PromoService promos;
    private final MarketingFlags flags;
    private final MarketingEventService events;

    MarketingConsumerController(PromoService promos, MarketingFlags flags, MarketingEventService events) {
        this.promos = promos;
        this.flags = flags;
        this.events = events;
    }

    /** Previews a code for a service at checkout (no state change). */
    @PostMapping("/promo/quote")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PromoService.Quote quote(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody QuoteRequest body) {
        if (body.serviceId() == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "service_required", "A service is required");
        }
        return guarded(jwt.getSubject(), () -> promos.quoteForOffer(jwt.getSubject(), body.code(), body.serviceId()));
    }

    /** Applies the code to the customer's own order; idempotent per order (Idempotency-Key is stored for traceability). */
    @PostMapping("/orders/{orderId}/promo")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PromoService.Quote apply(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID orderId, @Valid @RequestBody ApplyRequest body,
                             @RequestHeader(value = "Idempotency-Key", required = false) String key) {
        String idem = key == null || key.isBlank() ? null : key.substring(0, Math.min(key.length(), 128));
        PromoService.Quote q = guarded(jwt.getSubject(), () -> promos.reserve(jwt.getSubject(), orderId, body.code(), idem));
        events.record("promo_code_applied", "applied:" + orderId, jwt.getSubject(), PromoService.SERVICE_ID, null, null,
                Map.of("promo", q.code(), "discount_tenge", q.discountTenge()));
        return q;
    }

    @DeleteMapping("/orders/{orderId}/promo")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> release(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID orderId) {
        promos.release(jwt.getSubject(), orderId);
        return ResponseEntity.noContent().build();
    }

    /** Client-reportable events only (see the catalog); backend-owned events are refused here. */
    @PostMapping("/events")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> event(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody EventRequest body) {
        if (!MarketingEvents.clientReportable(body.name())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "event_not_allowed", "This event cannot be reported by a client");
        }
        events.record(body.name(), body.dedupeKey(), jwt.getSubject(), body.service(), body.city(), body.campaignId(), body.props());
        return ResponseEntity.accepted().build();
    }

    private <T> T guarded(String subject, java.util.function.Supplier<T> action) {
        flags.require("marketing.promo_codes");
        if (events.recentCount("promo_code_rejected", subject, ATTEMPT_WINDOW_MINUTES) >= MAX_FAILED_ATTEMPTS) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "promo_rate_limited", "Too many attempts, try again later");
        }
        try {
            return action.get();
        } catch (PromoRejection r) {
            events.record("promo_code_rejected", "rejected:" + UUID.randomUUID(), subject, PromoService.SERVICE_ID, null, null, Map.of("reason", r.code()));
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "promo_" + r.code(), r.getMessage());
        }
    }
}
