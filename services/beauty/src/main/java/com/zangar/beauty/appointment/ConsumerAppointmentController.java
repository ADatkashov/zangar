package com.zangar.beauty.appointment;

import com.zangar.beauty.catalog.CatalogController;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ConsumerAppointmentController {
    private static final String ANY_ROLE =
            "hasAnyAuthority('ROLE_consumer','ROLE_business','ROLE_pro','ROLE_control')";

    private final AppointmentService appointments;
    private final AppointmentReviewService reviews;
    private final SlotsService slots;

    public ConsumerAppointmentController(AppointmentService appointments, AppointmentReviewService reviews, SlotsService slots) {
        this.appointments = appointments;
        this.reviews = reviews;
        this.slots = slots;
    }

    public record CreateRequest(
            @NotNull UUID serviceId,
            UUID specialistId,
            @NotNull OffsetDateTime slotStart) {}

    public record CancelRequest(@Size(max = 300) String reason) {}

    public record RescheduleRequest(@NotNull OffsetDateTime slotStart) {}

    public record ReviewWrite(
            @NotNull @Min(1) @Max(5) Integer rating,
            Boolean punctual,
            Boolean quality,
            Boolean tidy,
            @Size(max = 500) String comment) {}

    @GetMapping("/api/v1/catalog/services/{id}/slots")
    @PreAuthorize(ANY_ROLE)
    List<AppointmentViews.SlotView> slots(
            @PathVariable UUID id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) UUID specialistId) {
        return slots.slots(id, specialistId, date);
    }

    @PostMapping("/api/v1/consumer/appointments")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<AppointmentViews.AppointmentView> create(
            @AuthenticationPrincipal Jwt jwt,
            @RequestHeader(value = "Idempotency-Key", required = false) String key,
            @Valid @RequestBody CreateRequest body) {
        var created = appointments.create(jwt.getSubject(), key,
                new AppointmentService.CreateAppointment(body.serviceId(), body.specialistId(), body.slotStart()));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/consumer/appointments")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<AppointmentViews.AppointmentView> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "ru") String lang,
            @RequestParam(required = false) String status) {
        return appointments.consumerAppointments(jwt.getSubject(), CatalogController.language(lang), status);
    }

    @GetMapping("/api/v1/consumer/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentViews.AppointmentView detail(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(defaultValue = "ru") String lang) {
        return appointments.consumerAppointment(jwt.getSubject(), id, CatalogController.language(lang));
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentViews.AppointmentView cancel(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestBody(required = false) CancelRequest body) {
        return appointments.cancelConsumer(jwt.getSubject(), id, body == null ? null : body.reason());
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/confirm-completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentViews.AppointmentView confirmCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.confirmCompletion(jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewViews.ReviewView> createReview(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReviewWrite body) {
        var created = reviews.createReview(jwt.getSubject(), id,
                new AppointmentReviewService.ReviewInput(body.rating(), body.punctual(), body.quality(), body.tidy(), body.comment()));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/consumer/appointments/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewViews.ReviewView review(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return reviews.consumerReview(jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentViews.AppointmentView reschedule(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody RescheduleRequest body) {
        return appointments.rescheduleConsumer(jwt.getSubject(), id, body.slotStart());
    }
}
