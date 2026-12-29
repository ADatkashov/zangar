package com.zangar.beauty.appointment.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.application.RescheduleSlotsService;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.api.shared.ListResponses;
import org.springframework.format.annotation.DateTimeFormat;
import java.time.LocalDate;
import com.zangar.beauty.appointment.application.AppointmentReviewService;
import com.zangar.beauty.appointment.application.BusinessAppointmentService;
import com.zangar.beauty.appointment.application.SpecialistTimeOffService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.appointment.domain.TimeOffView;
import com.zangar.beauty.security.TenantAccess;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessAppointmentController {
    private final BusinessAppointmentService appointments;
    private final SpecialistTimeOffService timeOff;
    private final AppointmentReviewService reviews;
    private final TenantAccess tenants;
    private final RescheduleSlotsService rescheduling;

    public BusinessAppointmentController(BusinessAppointmentService appointments, SpecialistTimeOffService timeOff,
                                         AppointmentReviewService reviews, TenantAccess tenants, RescheduleSlotsService rescheduling) {
        this.rescheduling = rescheduling;
        this.appointments = appointments;
        this.timeOff = timeOff;
        this.reviews = reviews;
        this.tenants = tenants;
    }

    public record ConfirmRequest(UUID specialistId) {}
    public record AssignRequest(@NotNull UUID specialistId) {}
    public record RescheduleRequest(@NotNull OffsetDateTime slotStart, UUID specialistId) {}
    public record TimeOffWrite(
            @NotNull OffsetDateTime startsAt,
            @NotNull OffsetDateTime endsAt,
            @Size(max = 120) String reason) {}

    @GetMapping("/api/v1/partner/appointments")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<List<AppointmentView>> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size) {
        return ListResponses.of(appointments.appointments(tenants.partnerOf(jwt).id(), status, new ListWindow(from, to, page, size)));
    }

    @GetMapping("/api/v1/partner/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.appointment(tenants.partnerOf(jwt).id(), id);
    }

    @GetMapping("/api/v1/partner/appointments/{id}/reschedule-slots")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<SlotView> rescheduleSlots(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) UUID specialistId) {
        return rescheduling.partnerSlots(tenants.partnerOf(jwt).id(), id, date, specialistId);
    }

    @GetMapping("/api/v1/partner/appointments/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ReviewView review(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return reviews.partnerReview(tenants.partnerOf(jwt).id(), id);
    }

    @GetMapping("/api/v1/partner/reviews")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ReviewView> reviews(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Boolean published) {
        return reviews.partnerReviews(tenants.partnerOf(jwt).id(), published);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView confirm(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion,
            @RequestBody(required = false) ConfirmRequest body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        return appointments.confirm(partner.id(), jwt.getSubject(), id, body == null ? null : body.specialistId(), expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.decline(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/assign")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView assign(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion,
            @Valid @RequestBody AssignRequest body) {
        return appointments.assign(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, body.specialistId(), expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView cancel(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.cancel(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView start(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.start(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.complete(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/no-show")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView noShow(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.noShow(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/partner/appointments/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    AppointmentView reschedule(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion,
            @Valid @RequestBody RescheduleRequest body) {
        return appointments.reschedule(tenants.partnerOf(jwt).id(), jwt.getSubject(), id, body.slotStart(), body.specialistId(), expectedVersion);
    }

    @PostMapping("/api/v1/partner/specialists/{specialistId}/time-off")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<TimeOffView> createTimeOff(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID specialistId,
            @Valid @RequestBody TimeOffWrite body) {
        var created = timeOff.createTimeOff(tenants.partnerOf(jwt).id(), specialistId, body.startsAt(), body.endsAt(), body.reason());
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/partner/specialists/{specialistId}/time-off")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<TimeOffView> timeOffs(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID specialistId) {
        return timeOff.timeOffs(tenants.partnerOf(jwt).id(), specialistId);
    }

    @DeleteMapping("/api/v1/partner/specialists/{specialistId}/time-off/{timeOffId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> deleteTimeOff(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID specialistId,
            @PathVariable UUID timeOffId) {
        timeOff.deleteTimeOff(tenants.partnerOf(jwt).id(), specialistId, timeOffId);
        return ResponseEntity.noContent().build();
    }
}
