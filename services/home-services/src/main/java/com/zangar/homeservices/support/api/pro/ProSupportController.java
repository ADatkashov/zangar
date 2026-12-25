package com.zangar.homeservices.support.api.pro;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.support.application.SupportModels.SupportInput;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.application.pro.ProSupportService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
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

/** A specialist's support requests and the requests raised from a job. */
@RestController
class ProSupportController {
    record RescheduleRequestInput(@NotNull OffsetDateTime requestedSlot, @Size(max = 500) String reason) {}

    record ProblemReportInput(@NotBlank @Pattern(regexp = "[a-z][a-z_]{1,39}") String reason, @NotBlank @Size(min = 5, max = 900) String comment) {}

    private final ProSupportService service;

    ProSupportController(ProSupportService service) {
        this.service = service;
    }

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
        return ResponseEntity.status(HttpStatus.CREATED).body(service.proRescheduleRequest(jwt.getSubject(), id, in.requestedSlot(), in.reason()));
    }

    @PostMapping("/api/v1/pro/jobs/{id}/problem")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<SupportView> proProblemReport(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ProblemReportInput in) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.proProblemReport(jwt.getSubject(), id, in.reason(), in.comment()));
    }
}
