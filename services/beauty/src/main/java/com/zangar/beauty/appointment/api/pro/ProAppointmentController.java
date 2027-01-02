package com.zangar.beauty.appointment.api.pro;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.api.shared.ListResponses;
import org.springframework.format.annotation.DateTimeFormat;
import java.time.LocalDate;
import org.springframework.http.ResponseEntity;
import com.zangar.beauty.appointment.application.AppointmentReviewService;
import com.zangar.beauty.appointment.application.ProAppointmentService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.security.TenantAccess;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.SPECIALIST)
public class ProAppointmentController {
    private final ProAppointmentService appointments;
    private final AppointmentReviewService reviews;
    private final TenantAccess tenants;

    public ProAppointmentController(ProAppointmentService appointments, AppointmentReviewService reviews, TenantAccess tenants) {
        this.appointments = appointments;
        this.reviews = reviews;
        this.tenants = tenants;
    }

    @GetMapping("/api/v1/pro/appointments")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<List<AppointmentView>> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size) {
        return ListResponses.of(appointments.appointments(tenants.specialistOf(jwt).id(), status, new ListWindow(from, to, page, size)));
    }

    @GetMapping("/api/v1/pro/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentView detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.appointment(tenants.specialistOf(jwt).id(), id);
    }

    @GetMapping("/api/v1/pro/reviews")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ReviewView> reviews(@AuthenticationPrincipal Jwt jwt) {
        return reviews.proReviews(tenants.specialistOf(jwt).id());
    }

    @PostMapping("/api/v1/pro/appointments/{id}/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentView accept(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.accept(tenants.specialistOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.decline(tenants.specialistOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentView start(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.start(tenants.specialistOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion) {
        return appointments.complete(tenants.specialistOf(jwt).id(), jwt.getSubject(), id, expectedVersion);
    }
}
