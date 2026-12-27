package com.zangar.homeservices.disputes.api.pro;

import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.application.pro.ProDisputeService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Disputes on the specialist's jobs. */
@RestController
@RequestMapping("/api/v1")
class ProDisputeController {
    private final ProDisputeService disputes;

    ProDisputeController(ProDisputeService disputes) {
        this.disputes = disputes;
    }

    @GetMapping("/pro/disputes")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProDisputeView> proDisputes(@AuthenticationPrincipal Jwt jwt) { return disputes.proDisputes(jwt.getSubject()); }

    @GetMapping("/pro/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ThreadMessageView> proDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return disputes.proDisputeMessages(jwt.getSubject(), id);
    }

    @PostMapping("/pro/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<ThreadMessageView> proPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                                            @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.proPostDisputeMessage(jwt.getSubject(), id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }
}
