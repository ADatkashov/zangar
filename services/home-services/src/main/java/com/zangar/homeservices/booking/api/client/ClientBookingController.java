package com.zangar.homeservices.booking.api.client;

import com.zangar.homeservices.booking.application.Dtos.CancelOrder;
import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderQueryDtos.TimelineEntry;
import com.zangar.homeservices.booking.application.client.ClientBookingService;
import com.zangar.homeservices.catalog.application.CatalogDtos.SlotView;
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

/** The customer's booking requests. Identity comes only from the token. */
@RestController
@RequestMapping("/api/v1")
class ClientBookingController {
    private final ClientBookingService service;

    ClientBookingController(ClientBookingService service) {
        this.service = service;
    }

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
    BookingView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody(required = false) CancelOrder body) {
        return service.cancel(jwt.getSubject(), id, body == null ? null : body.reason(), body == null ? null : body.category());
    }

    @PostMapping("/booking-requests/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    BookingView reschedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reschedule body) {
        return service.reschedule(jwt.getSubject(), id, body.slot());
    }

    @GetMapping("/booking-requests/{id}/events")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<TimelineEntry> timeline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.timeline(jwt.getSubject(), id); }
}
