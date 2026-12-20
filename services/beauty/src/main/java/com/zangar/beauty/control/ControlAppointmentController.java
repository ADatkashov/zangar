package com.zangar.beauty.control;

import com.zangar.beauty.appointment.AppointmentReviewService;
import com.zangar.beauty.appointment.AppointmentService;
import com.zangar.beauty.appointment.AppointmentViews;
import com.zangar.beauty.appointment.ReviewViews;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control registry and review moderation. Views never include the consumer subject. */
@RestController
public class ControlAppointmentController {
    private final AppointmentService appointments;
    private final AppointmentReviewService reviews;

    public ControlAppointmentController(AppointmentService appointments, AppointmentReviewService reviews) {
        this.appointments = appointments;
        this.reviews = reviews;
    }

    public record PublicationWrite(@NotNull Boolean published) {}

    @GetMapping("/api/v1/control/appointments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<AppointmentViews.AppointmentView> appointments(
            @RequestParam(required = false) UUID partnerId,
            @RequestParam(required = false) String status) {
        return appointments.controlAppointments(partnerId, status);
    }

    @GetMapping("/api/v1/control/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AppointmentViews.AppointmentView appointment(@PathVariable UUID id) {
        return appointments.controlAppointment(id);
    }

    @GetMapping("/api/v1/control/reviews")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ReviewViews.ReviewView> reviews(@RequestParam(required = false) Boolean published) {
        return reviews.controlReviews(published);
    }

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ReviewViews.ReviewView publication(@PathVariable UUID id, @Valid @RequestBody PublicationWrite body) {
        return reviews.setReviewPublished(id, body.published());
    }
}
