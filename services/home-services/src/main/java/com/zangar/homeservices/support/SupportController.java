package com.zangar.homeservices.support;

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
class SupportController {
    private final SupportService service;

    SupportController(SupportService service) { this.service = service; }

    record SupportView(UUID id, String category, UUID bookingId, String message, String status, String reply, OffsetDateTime createdAt, OffsetDateTime repliedAt) {}

    record SupportInput(@NotBlank @Pattern(regexp = "order|payment|app|other") String category, UUID bookingId, @NotBlank @Size(min = 5, max = 1000) String message) {}

    record ReplyInput(@NotBlank @Size(max = 1000) String reply) {}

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
    List<SupportView> queue(@RequestParam(defaultValue = "open") @Pattern(regexp = "open|answered") String status) { return service.queue(status); }

    @PostMapping("/api/v1/control/support-requests/{id}/reply")
    @PreAuthorize("hasAuthority('ROLE_control')")
    SupportView reply(@PathVariable UUID id, @Valid @RequestBody ReplyInput in) { return service.reply(id, in.reply()); }
}
