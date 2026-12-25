package com.zangar.homeservices.disputes.api.control;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.application.control.ControlDisputeThreadService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control's dispute list, direct resolution and thread. */
@RestController
@RequestMapping("/api/v1")
class ControlDisputeThreadController {
    private final ControlDisputeThreadService disputes;

    ControlDisputeThreadController(ControlDisputeThreadService disputes) {
        this.disputes = disputes;
    }

    @GetMapping("/control/disputes")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlDisputeView> controlDisputes() { return disputes.controlDisputes(); }

    @PostMapping("/control/disputes/{id}/resolve")
    @PreAuthorize("hasAuthority('ROLE_control')")
    DisputeView resolveDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ResolveDispute body) {
        return disputes.resolveDispute(jwt.getSubject(), id, body);
    }

    @GetMapping("/control/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ThreadMessageView> controlDisputeMessages(@PathVariable UUID id) {
        return disputes.controlDisputeMessages(id);
    }

    @PostMapping("/control/disputes/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<ThreadMessageView> controlPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                                                @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.postDisputeMessage(jwt.getSubject(), id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/control/disputes/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlDisputePhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) {
        return disputes.controlDisputePhotoUrl(id, photoId);
    }
}
