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
    private final DisputeService disputes;

    BookingControllers(BookingService service, OrdersService orders, ControlService control, DisputeService disputes) {
        this.service = service;
        this.orders = orders;
        this.control = control;
        this.disputes = disputes;
    }

    // ---- consumer -------------------------------------------------------------------------------------------------

    @GetMapping("/services")
    List<ServiceView> services(@RequestParam(defaultValue = "almaty") String city, @RequestParam(required = false) UUID category) {
        return service.services(city.strip().toLowerCase(), category);
    }

    @GetMapping("/categories")
    List<CategoryView> categories() { return service.categories(); }

    @GetMapping("/partner/categories")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<CategoryView> partnerCategories() { return service.categories(); }

    @GetMapping("/services/{id}")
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

    @GetMapping("/partner/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerDisputeView> partnerDisputesAll(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return disputes.partnerDisputesAll(jwt.getSubject(), status);
    }

    @GetMapping("/partner/services/{id}/stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceStatsView serviceStats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.serviceStats(jwt.getSubject(), id);
    }

    @GetMapping("/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule specialistSchedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.specialistSchedule(jwt.getSubject(), id);
    }

    @PutMapping("/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSpecialistSchedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Schedule body) {
        return service.replaceSpecialistSchedule(jwt.getSubject(), id, body);
    }

    @GetMapping("/partner/team-stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    TeamStatsView teamStats(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String from,
                            @RequestParam(required = false) String to) {
        return service.teamStats(jwt.getSubject(), from, to);
    }

    @GetMapping("/partner/specialists/{id}/stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistStatsView specialistStats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.specialistStats(jwt.getSubject(), id);
    }

    @GetMapping("/partner/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerProfileView partnerProfile(@AuthenticationPrincipal Jwt jwt) {
        return service.partnerProfile(jwt.getSubject());
    }

    @PutMapping("/partner/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerProfileView updatePartnerProfile(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerProfileInput body) {
        return service.updatePartnerProfile(jwt.getSubject(), body);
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

    @PostMapping("/partner/booking-requests/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_business')")
    CallSessionView requestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.requestCall(jwt.getSubject(), id);
    }

    @PostMapping("/partner/booking-requests/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerBookingView partnerCancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                     @RequestBody(required = false) @Valid OrderDtos.CancelOrder body) {
        return service.partnerCancel(jwt.getSubject(), id, body == null ? null : body.category());
    }

    @GetMapping("/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<SpecialistView> specialists(@AuthenticationPrincipal Jwt jwt) { return service.specialists(jwt.getSubject()); }

    @PostMapping("/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<SpecialistView> partnerCreateSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerCreateSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.partnerCreateSpecialist(jwt.getSubject(), body));
    }

    @PostMapping("/partner/specialists/invite")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<SpecialistView> inviteSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody InviteSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.inviteSpecialist(jwt.getSubject(), body));
    }

    @PostMapping("/partner/specialists/{id}/invite/resend")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistView resendInvite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.resendInvite(jwt.getSubject(), id);
    }

    @PutMapping("/partner/specialists/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistView updateSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateSpecialist body) {
        return service.updateSpecialist(jwt.getSubject(), id, body);
    }

    @GetMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule schedule(@AuthenticationPrincipal Jwt jwt) { return service.schedule(jwt.getSubject()); }

    @PutMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Schedule body) { return service.replaceSchedule(jwt.getSubject(), body); }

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

    @PutMapping("/partner/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView updateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateOffer body) { return service.updateOffer(jwt.getSubject(), id, body); }

    @PostMapping("/partner/services/{id}/activate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView activateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.activateOffer(jwt.getSubject(), id); }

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

    /** B2: platform-mediated call to the booking's customer (masked name only, no phone numbers). */
    @PostMapping("/pro/jobs/{id}/call")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    CallSessionView proRequestCall(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.requestProCall(jwt.getSubject(), id); }

    @GetMapping("/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView proMe(@AuthenticationPrincipal Jwt jwt) { return service.proMe(jwt.getSubject()); }

    /** B13: accept a company invitation with the account's verified phone (auto-link, idempotent). */
    @PostMapping("/pro/invite/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView acceptInvite(@AuthenticationPrincipal Jwt jwt) { return service.acceptInvite(jwt.getSubject()); }

    @PutMapping("/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView proAvailability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityInput body) {
        return service.setProAvailability(jwt.getSubject(), body);
    }

    @GetMapping("/pro/reviews")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProReviewView> proReviews(@AuthenticationPrincipal Jwt jwt) { return service.proReviews(jwt.getSubject()); }

    @GetMapping("/pro/schedule")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Schedule proSchedule(@AuthenticationPrincipal Jwt jwt) { return service.proSchedule(jwt.getSubject()); }

    @GetMapping("/pro/disputes")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProDisputeView> proDisputes(@AuthenticationPrincipal Jwt jwt) { return disputes.proDisputes(jwt.getSubject()); }

    @GetMapping("/pro/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ThreadMessageView> proDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return disputes.proDisputeMessages(jwt.getSubject(), id);
    }

    @PostMapping("/pro/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<ThreadMessageView> proPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                                            @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.proPostDisputeMessage(jwt.getSubject(), id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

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

    @GetMapping("/control/categories")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CategoryView> controlCategories() { return control.controlCategories(); }

    @PostMapping("/control/categories")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<CategoryView> createCategory(@Valid @RequestBody CategoryInput body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(control.createCategory(body));
    }

    @PutMapping("/control/categories/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    CategoryView updateCategory(@PathVariable UUID id, @Valid @RequestBody CategoryInput body) { return control.updateCategory(id, body); }

    @GetMapping("/control/services")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlServiceView> controlServices() { return control.controlServices(); }

    @PostMapping("/control/services/{id}/activate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlServiceView> controlActivate(@PathVariable UUID id) { return control.setServiceActive(id, true); }

    @PostMapping("/control/services/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlServiceView> controlDeactivate(@PathVariable UUID id) { return control.setServiceActive(id, false); }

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

    @GetMapping("/control/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<EstimateView> controlEstimates(@PathVariable UUID id) { return service.controlEstimates(id); }

    // ---- estimates and extra work ---------------------------------------------------------------------------------

    @GetMapping("/pro/jobs/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<EstimateView> proEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proEstimates(jwt.getSubject(), id); }

    @PostMapping("/pro/jobs/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<EstimateView> propose(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ProposeEstimate body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.propose(jwt.getSubject(), id, body));
    }

    @PostMapping("/pro/jobs/{id}/estimates/{estimateId}/withdraw")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    EstimateView withdraw(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.withdraw(jwt.getSubject(), id, estimateId);
    }

    @GetMapping("/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<EstimateView> consumerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerEstimates(jwt.getSubject(), id); }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/approve")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView approve(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, true);
    }

    @PostMapping("/booking-requests/{id}/estimates/{estimateId}/reject")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateView reject(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID estimateId) {
        return service.decideEstimate(jwt.getSubject(), id, estimateId, false);
    }

    @GetMapping("/partner/booking-requests/{id}/estimates")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<EstimateView> partnerEstimates(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerEstimates(jwt.getSubject(), id); }

    // ---- photo evidence ----------------------------------------------------------------------------------------------

    @PostMapping("/pro/jobs/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<PhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RequestPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.requestPhoto(jwt.getSubject(), id, body));
    }

    @PostMapping("/pro/jobs/{id}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.confirmPhoto(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/pro/jobs/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<PhotoView> proPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proPhotos(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<PhotoView> consumerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerPhotos(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PhotoView> partnerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerPhotos(jwt.getSubject(), id); }

    @GetMapping("/pro/jobs/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoViewUrl proPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.proPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl consumerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.consumerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/partner/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.partnerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/control/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<PhotoView> controlPhotos(@PathVariable UUID id) { return service.controlPhotos(id); }

    @GetMapping("/control/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlPhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) { return service.controlPhotoUrl(id, photoId); }

    // ---- reviews and disputes -------------------------------------------------------------------------------------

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

    @PostMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<DisputeView> openDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OpenDispute body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.openDispute(jwt.getSubject(), id, body));
    }

    @GetMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<DisputeView> consumerDisputes(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return disputes.consumerDisputes(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<DisputeView> partnerDisputes(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return disputes.partnerDisputes(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ThreadMessageView> partnerDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.partnerDisputeMessages(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ThreadMessageView> partnerPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.partnerPostDisputeMessage(jwt.getSubject(), id, disputeId, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ThreadPhotoUpload> partnerRequestDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody RequestThreadPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.partnerRequestDisputePhoto(jwt.getSubject(), id, disputeId, body));
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ThreadPhotoView partnerConfirmDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.partnerConfirmDisputePhoto(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerDisputePhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.partnerDisputePhotoUrl(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/control/disputes")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlDisputeView> controlDisputes() { return disputes.controlDisputes(); }

    @PostMapping("/control/disputes/{id}/resolve")
    @PreAuthorize("hasAuthority('ROLE_control')")
    DisputeView resolveDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ResolveDispute body) {
        return disputes.resolveDispute(jwt.getSubject(), id, body);
    }

    // ---- dispute threads --------------------------------------------------------------------------------------------

    @GetMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ThreadMessageView> consumerDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.consumerDisputeMessages(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadMessageView> consumerPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.postDisputeMessage(jwt.getSubject(), "consumer", id, disputeId, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DisputeView cancelDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.cancelDispute(jwt.getSubject(), id, disputeId);
    }

    @GetMapping("/control/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ThreadMessageView> controlDisputeMessages(@PathVariable UUID id) {
        return disputes.controlDisputeMessages(id);
    }

    @PostMapping("/control/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<ThreadMessageView> controlPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                                                @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.postDisputeMessage(jwt.getSubject(), "control", null, id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadPhotoUpload> requestDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                          @Valid @RequestBody RequestThreadPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.requestDisputePhoto(jwt.getSubject(), id, disputeId, body));
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ThreadPhotoView confirmDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.confirmDisputePhoto(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl disputePhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.disputePhotoUrl(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/control/disputes/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlDisputePhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) {
        return disputes.controlDisputePhotoUrl(id, photoId);
    }
}
