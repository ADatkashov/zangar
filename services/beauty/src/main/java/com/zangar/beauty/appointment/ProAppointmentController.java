package com.zangar.beauty.appointment;

import com.zangar.beauty.security.TenantAccess;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ProAppointmentController {
    private final AppointmentService appointments;
    private final AppointmentReviewService reviews;
    private final TenantAccess tenants;

    public ProAppointmentController(AppointmentService appointments, AppointmentReviewService reviews, TenantAccess tenants) {
        this.appointments = appointments;
        this.reviews = reviews;
        this.tenants = tenants;
    }

    @GetMapping("/api/v1/pro/appointments")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<AppointmentViews.AppointmentView> list(@AuthenticationPrincipal Jwt jwt) {
        return appointments.proAppointments(tenants.specialistOf(jwt).id());
    }

    @GetMapping("/api/v1/pro/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentViews.AppointmentView detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.proAppointment(tenants.specialistOf(jwt).id(), id);
    }

    @GetMapping("/api/v1/pro/reviews")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ReviewViews.ReviewView> reviews(@AuthenticationPrincipal Jwt jwt) {
        return reviews.proReviews(tenants.specialistOf(jwt).id());
    }

    @PostMapping("/api/v1/pro/appointments/{id}/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentViews.AppointmentView accept(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.acceptPro(tenants.specialistOf(jwt).id(), jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentViews.AppointmentView decline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.declinePro(tenants.specialistOf(jwt).id(), jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentViews.AppointmentView start(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.startPro(tenants.specialistOf(jwt).id(), jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/pro/appointments/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    AppointmentViews.AppointmentView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.completePro(tenants.specialistOf(jwt).id(), jwt.getSubject(), id);
    }
}
