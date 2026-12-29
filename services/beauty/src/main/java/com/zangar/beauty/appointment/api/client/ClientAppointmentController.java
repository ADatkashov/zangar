package com.zangar.beauty.appointment.api.client;

import com.zangar.beauty.appointment.domain.ListLimits;
import com.zangar.beauty.shared.Merged;
import java.util.function.Supplier;
import java.util.Optional;
import java.util.Comparator;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.application.AppointmentReviewService;
import com.zangar.beauty.appointment.application.ClientAppointmentService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.ReviewInput;
import com.zangar.beauty.appointment.domain.ReviewView;
import com.zangar.beauty.catalog.domain.Languages;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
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
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.APPOINTMENT)
public class ClientAppointmentController {
    private final Shards shards;
    private final ClientAppointmentService appointments;
    private final AppointmentReviewService reviews;

    public ClientAppointmentController(ClientAppointmentService appointments, AppointmentReviewService reviews, Shards shards) {
        this.shards = shards;
        this.appointments = appointments;
        this.reviews = reviews;
    }

    public record CreateRequest(
            UUID serviceId,
            @Size(max = CreateAppointment.MAX_SERVICES) List<UUID> serviceIds,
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

    @PostMapping("/api/v1/consumer/appointments")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<AppointmentView> create(
            @AuthenticationPrincipal Jwt jwt,
            @RequestHeader(value = "Idempotency-Key", required = false) String key,
            @Valid @RequestBody CreateRequest body) {
        var request = CreateAppointment.of(body.serviceId(), body.serviceIds(), body.specialistId(), body.slotStart());
        var created = onBookingShard(jwt.getSubject(), key, request,
                () -> appointments.create(jwt.getSubject(), key, request));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/consumer/appointments")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<AppointmentView> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = Languages.DEFAULT) String lang,
            @RequestParam(required = false) String status) {
        return Merged.list(shards, ListLimits.MAX_ROWS,
                Comparator.comparing(AppointmentView::slotStart, Comparator.reverseOrder())
                        .thenComparing(a -> a.id().toString()),
                () -> appointments.appointments(jwt.getSubject(), Languages.language(lang), status));
    }

    /** A replayed key belongs to the shard that holds its appointment; a new booking to the shard of its services. */
    private <T> T onBookingShard(String consumer, String key, CreateAppointment request, Supplier<T> work) {
        if (!shards.several()) {
            return work.get();
        }
        var replay = key == null ? Optional.<String>empty() : shards.find(
                "SELECT city_id FROM appointment_request WHERE consumer_subject = ? AND idempotency_key = ?",
                consumer, key);
        return replay.map(code -> shards.on(code, work)).orElseGet(() -> shards.owner(
                "SELECT city_id FROM service_offer WHERE id = ?", work, request.serviceIds().getFirst()));
    }

    @GetMapping("/api/v1/consumer/appointments/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentView detail(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(defaultValue = Languages.DEFAULT) String lang) {
        return appointments.appointment(jwt.getSubject(), id, Languages.language(lang));
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentView cancel(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion,
            @RequestBody(required = false) CancelRequest body) {
        return appointments.cancel(jwt.getSubject(), id, body == null ? null : body.reason(), expectedVersion);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/confirm-completion")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentView confirmCompletion(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.confirmCompletion(jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewView> createReview(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReviewWrite body) {
        var created = reviews.createReview(jwt.getSubject(), id,
                new ReviewInput(body.rating(), body.punctual(), body.quality(), body.tidy(), body.comment()));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/consumer/appointments/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewView review(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return reviews.consumerReview(jwt.getSubject(), id);
    }

    @PostMapping("/api/v1/consumer/appointments/{id}/reschedule")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    AppointmentView reschedule(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) Integer expectedVersion,
            @Valid @RequestBody RescheduleRequest body) {
        return appointments.reschedule(jwt.getSubject(), id, body.slotStart(), expectedVersion);
    }
}
