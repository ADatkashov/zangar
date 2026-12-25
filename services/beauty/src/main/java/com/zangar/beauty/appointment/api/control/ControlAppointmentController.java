package com.zangar.beauty.appointment.api.control;

import com.zangar.beauty.appointment.application.AppointmentReviewService;
import com.zangar.beauty.appointment.application.ControlAppointmentService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ReviewView;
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
    private final ControlAppointmentService appointments;
    private final AppointmentReviewService reviews;

    public ControlAppointmentController(ControlAppointmentService appointments, AppointmentReviewService reviews) {
        this.appointments = appointments;
        this.reviews = reviews;
    }

    public record PublicationWrite(@NotNull Boolean published) {}

    @GetMapping("/api/v1/control/appointments")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<AppointmentView> appointments(
            @RequestParam(required = false) UUID partnerId,
            @RequestParam(required = false) String status) {
        return appointments.appointments(partnerId, status);
    }

    @GetMapping("/api/v1/control/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AppointmentView appointment(@PathVariable UUID id) {
        return appointments.appointment(id);
    }

    @GetMapping("/api/v1/control/reviews")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ReviewView> reviews(@RequestParam(required = false) Boolean published) {
        return reviews.controlReviews(published);
    }

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ReviewView publication(@PathVariable UUID id, @Valid @RequestBody PublicationWrite body) {
        return reviews.setReviewPublished(id, body.published());
    }
}
