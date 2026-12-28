package com.zangar.beauty.appointment.api.control;

import com.zangar.beauty.appointment.application.AppointmentReviewService;
import com.zangar.beauty.appointment.application.ControlAppointmentService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ControlAppointmentDetail;
import com.zangar.beauty.appointment.domain.ControlAppointmentFilter;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control registry and review moderation. Views never include the consumer subject. */
@RestController
public class ControlAppointmentController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlAppointmentService appointments;
    private final AppointmentReviewService reviews;

    public ControlAppointmentController(ControlAppointmentService appointments, AppointmentReviewService reviews) {
        this.appointments = appointments;
        this.reviews = reviews;
    }

    public record PublicationWrite(@NotNull Boolean published) {}

    @GetMapping("/api/v1/control/appointments")
    @PreAuthorize(READ)
    PageResult<AppointmentView> appointments(
            @RequestParam(required = false) UUID partnerId,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return appointments.appointments(new ControlAppointmentFilter(partnerId, status, city, from, to),
                new PageQuery(page, size));
    }

    @GetMapping("/api/v1/control/appointments/{id}")
    @PreAuthorize(READ)
    ControlAppointmentDetail appointment(@PathVariable UUID id) {
        return appointments.appointment(id);
    }

    @GetMapping("/api/v1/control/reviews")
    @PreAuthorize(READ)
    PageResult<ReviewView> reviews(
            @RequestParam(required = false) Boolean published,
            @RequestParam(required = false) String city,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return reviews.controlReviews(published, city, new PageQuery(page, size));
    }

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')")
    ReviewView publication(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody PublicationWrite body) {
        return reviews.setReviewPublished(jwt, id, body.published());
    }
}
