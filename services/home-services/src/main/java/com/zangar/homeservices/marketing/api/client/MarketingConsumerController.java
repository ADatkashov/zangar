package com.zangar.homeservices.marketing.api.client;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.util.UUID;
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
import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.application.PromoModels.Quote;
import com.zangar.homeservices.marketing.application.client.PromoCodeEntryService;

/**
 * Consumer promo and event endpoints. The client only sends a code or an event name: price, discount and eligibility are
 * always computed on the server. Rejections are returned as 422 with a stable {@code promo_*} code the app localises.
 */
@RestController
@RequestMapping("/api/v1/me/marketing")
class MarketingConsumerController {
    record QuoteRequest(@NotBlank @Size(max = 40) String code, UUID serviceId) {}

    record ApplyRequest(@NotBlank @Size(max = 40) String code) {}

    record EventRequest(@NotBlank @Size(max = 60) String name, @NotBlank @Size(max = 120) String dedupeKey,
                        @Size(max = 40) String service, @Size(max = 40) String city, UUID campaignId, Map<String, Object> props) {}

    private final PromoCodeEntryService codes;
    private final MarketingEventService events;

    MarketingConsumerController(PromoCodeEntryService codes, MarketingEventService events) {
        this.codes = codes;
        this.events = events;
    }

    /** Previews a code for a service at checkout (no state change). */
    @PostMapping("/promo/quote")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Quote quote(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody QuoteRequest body) {
        return codes.quote(jwt.getSubject(), body.code(), body.serviceId());
    }

    /** Applies the code to the customer's own order; idempotent per order (Idempotency-Key is stored for traceability). */
    @PostMapping("/orders/{orderId}/promo")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Quote apply(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID orderId, @Valid @RequestBody ApplyRequest body,
                @RequestHeader(value = "Idempotency-Key", required = false) String key) {
        return codes.apply(jwt.getSubject(), orderId, body.code(), key);
    }

    @DeleteMapping("/orders/{orderId}/promo")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> release(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID orderId) {
        codes.release(jwt.getSubject(), orderId);
        return ResponseEntity.noContent().build();
    }

    /** Client-reportable events only (see the catalog); backend-owned events are refused here. */
    @PostMapping("/events")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> event(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody EventRequest body) {
        events.reportFromClient(body.name(), body.dedupeKey(), jwt.getSubject(), body.service(), body.city(), body.campaignId(), body.props());
        return ResponseEntity.accepted().build();
    }
}
