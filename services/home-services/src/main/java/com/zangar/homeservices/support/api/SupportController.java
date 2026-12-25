package com.zangar.homeservices.support.api;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.support.application.SupportPhotoService;
import com.zangar.homeservices.support.application.SupportService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Support requests: customers create and read their own; Control reads the open queue and answers. */
@RestController
public class SupportController {
    private final SupportService service;

    private final SupportPhotoService photos;

    public SupportController(SupportService service, SupportPhotoService photos) {
        this.service = service;
        this.photos = photos;
    }

    public record SupportView(UUID id, String category, UUID bookingId, String message, String status, String reply, OffsetDateTime createdAt, OffsetDateTime repliedAt) {}

    /** Control queue row: the request plus its linked order context. No consumer identity is exposed. */
    public record ControlSupportView(UUID id, String category, UUID bookingId, String message, String status, String reply,
                              OffsetDateTime createdAt, OffsetDateTime repliedAt, String orderNumber, String serviceTitle,
                              String partnerName, String specialistName, OffsetDateTime slot) {}

    public record SupportInput(@NotBlank @Pattern(regexp = "order|payment|app|other") String category, UUID bookingId, @NotBlank @Size(min = 5, max = 1000) String message,
                        @Size(max = 5) List<@jakarta.validation.constraints.NotNull UUID> photoIds) {}

    public record ReplyInput(@NotBlank @Size(max = 1000) String reply) {}

    public record RescheduleRequestInput(@jakarta.validation.constraints.NotNull OffsetDateTime requestedSlot, @Size(max = 500) String reason) {}

    public record ProblemReportInput(@NotBlank @Pattern(regexp = "[a-z][a-z_]{1,39}") String reason, @NotBlank @Size(min = 5, max = 900) String comment) {}

    @GetMapping("/api/v1/me/support-requests")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<SupportView> mine(@AuthenticationPrincipal Jwt jwt) { return service.mine(jwt.getSubject()); }

    /** Create by client-generated id; the same id again returns the stored request (201 first time, 200 on retry). */
    @PutMapping("/api/v1/me/support-requests/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<SupportView> create(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SupportInput in) {
        var r = service.create(jwt.getSubject(), id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/api/v1/control/support-requests")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlSupportView> queue(@RequestParam(required = false) @Pattern(regexp = "open|answered") String status) { return service.controlQueue(status); }

    @PostMapping("/api/v1/control/support-requests/{id}/reply")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SupportView reply(@PathVariable UUID id, @Valid @RequestBody ReplyInput in) { return service.reply(id, in.reply()); }

    @GetMapping("/api/v1/me/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ThreadMessageView> messages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.messages(jwt.getSubject(), id); }

    @PostMapping("/api/v1/me/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadMessageView> postMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ThreadMessageInput in) {
        var r = service.postMessage(jwt.getSubject(), "consumer", id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/api/v1/me/support-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadPhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RequestThreadPhoto in) {
        return ResponseEntity.status(HttpStatus.CREATED).body(photos.requestPhoto(jwt.getSubject(), id, in));
    }

    @PostMapping("/api/v1/me/support-requests/{id}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ThreadPhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.confirmPhoto(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/api/v1/me/support-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl photoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.photoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/api/v1/control/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ThreadMessageView> controlMessages(@PathVariable UUID id) { return service.controlMessages(id); }

    @PostMapping("/api/v1/control/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<ThreadMessageView> controlPostMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ThreadMessageInput in) {
        var r = service.postMessage(jwt.getSubject(), "control", id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/api/v1/control/support-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlPhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.controlPhotoUrl(id, photoId);
    }

    // ---- pro (specialist) support ------------------------------------------------------------------------------------

    @GetMapping("/api/v1/pro/support-requests")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<SupportView> proMine(@AuthenticationPrincipal Jwt jwt) { return service.proMine(jwt.getSubject()); }

    /** Same client-generated-id contract as the customer's create (201 first time, 200 on retry). */
    @PutMapping("/api/v1/pro/support-requests/{id}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<SupportView> proCreate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SupportInput in) {
        var r = service.createPro(jwt.getSubject(), id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/api/v1/pro/support-requests/{id}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    SupportView proRequest(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proRequest(jwt.getSubject(), id); }

    @GetMapping("/api/v1/pro/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ThreadMessageView> proMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proMessages(jwt.getSubject(), id); }

    @PostMapping("/api/v1/pro/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<ThreadMessageView> proPostMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ThreadMessageInput in) {
        var r = service.proPostMessage(jwt.getSubject(), id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/api/v1/pro/jobs/{id}/reschedule-request")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<SupportView> proRescheduleRequest(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RescheduleRequestInput in) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.proRescheduleRequest(jwt.getSubject(), id, in));
    }

    @PostMapping("/api/v1/pro/jobs/{id}/problem")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<SupportView> proProblemReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ProblemReportInput in) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.proProblemReport(jwt.getSubject(), id, in));
    }
}
