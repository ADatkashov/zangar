package com.zangar.beauty.appointment.api.client;

import java.util.function.Supplier;
import java.util.Optional;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.clientcontact.application.ClientDirectory;
import com.zangar.beauty.appointment.application.RescheduleSlotsService;
import com.zangar.beauty.appointment.domain.CancellationPolicy;
import com.zangar.beauty.appointment.domain.SlotView;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.appointment.api.shared.ListResponses;
import com.zangar.beauty.appointment.api.shared.MergedWindows;
import org.springframework.format.annotation.DateTimeFormat;
import java.time.LocalDate;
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
    private final ClientDirectory directory;
    private final ClientAppointmentService appointments;
    private final AppointmentReviewService reviews;
    private final RescheduleSlotsService rescheduling;

    public ClientAppointmentController(ClientAppointmentService appointments, AppointmentReviewService reviews,
                                       RescheduleSlotsService rescheduling, ClientDirectory directory,
                                       Shards shards) {
        this.shards = shards;
        this.directory = directory;
        this.rescheduling = rescheduling;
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
        // Read before the booking transaction: an identity call must not hold the salon lock.
        var contact = directory.contactOf(jwt);
        var created = onBookingShard(jwt.getSubject(), key, request,
                () -> appointments.create(jwt.getSubject(), key, request, contact));
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @GetMapping("/api/v1/consumer/appointments")
    @Routed(Routed.By.IN_HANDLER)
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<List<AppointmentView>> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = Languages.DEFAULT) String lang,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "200") int size) {
        var window = new ListWindow(from, to, page, size);
        return ListResponses.of(MergedWindows.of(shards, window, AppointmentView::slotStart,
                a -> a.id().toString(), one -> appointments.appointments(jwt.getSubject(), Languages.language(lang),
                        status, one)));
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

    @GetMapping("/api/v1/consumer/appointments/{id}/cancellation-policy")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    CancellationPolicy cancellationPolicy(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return appointments.cancellationPolicy(jwt.getSubject(), id);
    }

    @GetMapping("/api/v1/consumer/appointments/{id}/reschedule-slots")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<SlotView> rescheduleSlots(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return rescheduling.consumerSlots(jwt.getSubject(), id, date);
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
