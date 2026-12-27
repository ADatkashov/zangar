package com.zangar.homeservices.disputes.api.client;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.application.client.ClientDisputeService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's disputes on their own orders. */
@RestController
@RequestMapping("/api/v1")
class ClientDisputeController {
    private final ClientDisputeService disputes;

    ClientDisputeController(ClientDisputeService disputes) {
        this.disputes = disputes;
    }

    @PostMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<DisputeView> openDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OpenDispute body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.openDispute(jwt.getSubject(), id, body));
    }

    @GetMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<DisputeView> consumerDisputes(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return disputes.consumerDisputes(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ThreadMessageView> consumerDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.consumerDisputeMessages(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadMessageView> consumerPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.postDisputeMessage(jwt.getSubject(), id, disputeId, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DisputeView cancelDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.cancelDispute(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadPhotoUpload> requestDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                          @Valid @RequestBody RequestThreadPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.requestDisputePhoto(jwt.getSubject(), id, disputeId, body));
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ThreadPhotoView confirmDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.confirmDisputePhoto(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl disputePhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.disputePhotoUrl(jwt.getSubject(), id, disputeId, photoId);
    }
}
