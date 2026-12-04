package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import jakarta.validation.Valid;
import java.net.URI;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Thin HTTP layer. Authorization is declared per endpoint (deny by default); identity comes only from the token. */
@RestController
@RequestMapping("/api/v1")
class BookingControllers {
    private final BookingService service;

    BookingControllers(BookingService service) { this.service = service; }

    // ---- consumer -------------------------------------------------------------------------------------------------

    @GetMapping("/services")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ServiceView> services(@RequestParam(defaultValue = "almaty") String city) {
        return service.services(city.strip().toLowerCase());
    }

    @GetMapping("/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ServiceView service(@PathVariable UUID id) { return service.service(id); }

    @GetMapping("/services/{id}/slots")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<SlotView> slots(@PathVariable UUID id, @RequestParam LocalDate date) { return service.slots(id, date); }

    @PostMapping("/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<BookingView> create(@AuthenticationPrincipal Jwt jwt,
                                       @RequestHeader(value = "Idempotency-Key", required = false) String key,
                                       @Valid @RequestBody CreateBooking body) {
        var created = service.create(jwt.getSubject(), key, body);
        return ResponseEntity.status(created.replay() ? HttpStatus.OK : HttpStatus.CREATED)
                .location(URI.create("/api/v1/booking-requests/" + created.view().id()))
                .body(created.view());
    }

    @GetMapping("/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<BookingView> mine(@AuthenticationPrincipal Jwt jwt) { return service.mine(jwt.getSubject()); }

    @GetMapping("/booking-requests/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    BookingView mine(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.mine(jwt.getSubject(), id); }

    @PostMapping("/booking-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    BookingView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.cancel(jwt.getSubject(), id); }

    // ---- partner (role business; tenant resolved server-side from membership) ------------------------------------

    @GetMapping("/partner/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerBookingView> partnerRequests(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return service.partnerBookings(jwt.getSubject(), status);
    }

    @PostMapping("/partner/booking-requests/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.decide(jwt.getSubject(), id, true); }

    @PostMapping("/partner/booking-requests/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.decide(jwt.getSubject(), id, false); }

    @GetMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ServiceView> partnerServices(@AuthenticationPrincipal Jwt jwt) { return service.partnerOffers(jwt.getSubject()); }

    @PostMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ServiceView> createService(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateOffer body) {
        ServiceView v = service.createOffer(jwt.getSubject(), body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/services/" + v.id())).body(v);
    }

    @PostMapping("/partner/services/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView deactivateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.deactivateOffer(jwt.getSubject(), id); }

    // ---- control (onboarding of a partner; the only way a business user gets a tenant) -----------------------------

    @PostMapping("/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<PartnerView> createPartner(@Valid @RequestBody CreatePartner body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.createPartner(body));
    }
}
