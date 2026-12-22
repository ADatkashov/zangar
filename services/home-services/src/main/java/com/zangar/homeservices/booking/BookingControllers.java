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
    private final OrdersService orders;
    private final ControlService control;
    private final BusinessCompleteService businessComplete;

    BookingControllers(BookingService service, OrdersService orders, ControlService control, BusinessCompleteService businessComplete) {
        this.businessComplete = businessComplete;
        this.service = service;
        this.orders = orders;
        this.control = control;
    }

    // ---- consumer -------------------------------------------------------------------------------------------------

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
    BookingView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody(required = false) OrderDtos.CancelOrder body) {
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

    // ---- partner (role business; tenant resolved server-side from membership) ------------------------------------

    @GetMapping("/partner/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerBookingView> partnerRequests(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return service.partnerBookings(jwt.getSubject(), status);
    }

    @GetMapping("/partner/booking-requests/{id}/events")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerEventView> partnerEvents(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.partnerTimeline(jwt.getSubject(), id);
    }

    @PostMapping("/partner/booking-requests/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView confirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.decide(jwt.getSubject(), id, true); }

    @PostMapping("/partner/booking-requests/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                               @RequestBody(required = false) @Valid DeclineRequest body) {
        return service.decide(jwt.getSubject(), id, false, body);
    }

    @PostMapping("/partner/booking-requests/{id}/assign")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView assign(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Assign body) {
        return service.assign(jwt.getSubject(), id, body.specialistId());
    }

    @PostMapping("/partner/booking-requests/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerReschedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Reschedule body) {
        return service.partnerReschedule(jwt.getSubject(), id, body.slot());
    }

    @PostMapping("/partner/booking-requests/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerComplete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody BusinessComplete body) {
        return businessComplete.complete(jwt.getSubject(), id, body.reason());
    }

    @PostMapping("/partner/booking-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerCancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                     @RequestBody(required = false) @Valid OrderDtos.CancelOrder body) {
        return service.partnerCancel(jwt.getSubject(), id, body == null ? null : body.category());
    }

    // ---- control (onboarding of a partner; the only way a business user gets a tenant) -----------------------------

    @PostMapping("/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<PartnerView> createPartner(@Valid @RequestBody CreatePartner body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(control.createPartner(body));
    }

    // ---- pro (role pro; the specialist is resolved server-side from the token subject) ---------------------------------

    @GetMapping("/pro/jobs")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProJobView> proJobs(@AuthenticationPrincipal Jwt jwt) { return service.proJobs(jwt.getSubject()); }

    @PostMapping("/pro/jobs/{id}/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView accept(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "accept"); }

    @PostMapping("/pro/jobs/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView proDecline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                          @RequestBody(required = false) @Valid ProDeclineRequest body) { return service.proDecline(jwt.getSubject(), id, body); }

    @PostMapping("/pro/jobs/{id}/depart")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView depart(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "depart"); }

    @PostMapping("/pro/jobs/{id}/arrive")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView arrive(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "arrive"); }

    @PostMapping("/pro/jobs/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView start(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "start"); }

    @PostMapping("/pro/jobs/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "complete"); }

    @GetMapping("/pro/reviews")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProReviewView> proReviews(@AuthenticationPrincipal Jwt jwt) { return service.proReviews(jwt.getSubject()); }

    // ---- control additions ------------------------------------------------------------------------------------------

    @GetMapping("/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlPartnerView> controlPartners() { return control.controlPartners(); }

    @GetMapping("/control/partners/{id}/specialists")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<SpecialistView> controlSpecialists(@PathVariable UUID id) { return control.controlSpecialists(id); }

    @PutMapping("/control/partners/{id}/specialists/{specialistId}/account")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SpecialistView linkSpecialist(@PathVariable UUID id, @PathVariable UUID specialistId,
                                  @Valid @RequestBody LinkSpecialist body) {
        return control.linkSpecialist(id, specialistId, body);
    }

    @PostMapping("/control/partners/{id}/specialists")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<SpecialistView> createSpecialist(@PathVariable UUID id, @Valid @RequestBody CreateSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(control.createSpecialist(id, body));
    }

    @GetMapping("/control/performance")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PerformanceReport performance(@RequestParam(required = false) UUID specialistId,
                                  @RequestParam(required = false) UUID partnerId) {
        return control.performance(specialistId, partnerId);
    }

    @GetMapping("/control/dashboard")
    @PreAuthorize("hasAuthority('ROLE_control')")
    DashboardSummary dashboard() { return control.dashboard(); }

    @GetMapping("/control/clients/page")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ControlClientPage clientPage(@RequestParam(defaultValue = "") String q, @RequestParam(defaultValue = "all") String activity,
            @RequestParam(defaultValue = "last") String sort, @RequestParam(defaultValue = "10") int limit,
            @RequestParam(defaultValue = "0") int offset) {
        return control.clientPage(q, activity, sort, limit, offset);
    }

    @GetMapping("/control/clients")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlClientView> controlClients() { return control.controlClients(); }

    @GetMapping("/control/specialists")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlSpecialistView> controlSpecialists() { return control.controlSpecialists(); }

    @GetMapping("/control/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Schedule controlSpecialistSchedule(@PathVariable UUID id) { return control.controlSpecialistSchedule(id); }

    @GetMapping("/control/order-history")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ControlOrderPage orderHistory(@RequestParam(required = false) UUID partnerId,
                                  @RequestParam(required = false) UUID specialistId,
                                  @RequestParam(required = false) String status,
                                  @RequestParam(defaultValue = "") String q,
                                  @RequestParam(defaultValue = "0") int offset,
                                  @RequestParam(defaultValue = "8") int limit) {
        return control.orderHistory(partnerId, specialistId, status, q, offset, limit);
    }

    @GetMapping("/control/booking-requests")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlOrderView> controlOrders(@RequestParam(required = false) String status,
                                         @RequestParam(required = false) UUID specialistId) {
        return control.controlOrders(status, specialistId);
    }

    @GetMapping("/control/booking-requests/{id}/events")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<AuditEntry> audit(@PathVariable UUID id) { return control.audit(id); }

    // ---- reviews and completion -------------------------------------------------------------------------------------

    @PostMapping("/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewView> submitReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SubmitReview body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(orders.submitReview(jwt.getSubject(), id, body));
    }

    @GetMapping("/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewView consumerReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return orders.consumerReview(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ReviewView partnerReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerReview(jwt.getSubject(), id); }

    @PostMapping("/booking-requests/{id}/confirm-completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CompletionView confirmCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.confirmCompletion(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CompletionView consumerCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerCompletion(jwt.getSubject(), id); }

}
