package com.zangar.homeservices.disputes.api.business;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import com.zangar.homeservices.disputes.application.business.BusinessDisputeService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Disputes on the company's orders. */
@RestController
@RequestMapping("/api/v1")
class BusinessDisputeController {
    private final BusinessDisputeService disputes;

    BusinessDisputeController(BusinessDisputeService disputes) {
        this.disputes = disputes;
    }

    @PostMapping("/partner/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @org.springframework.web.bind.annotation.ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    DisputeView openPartnerDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OpenDispute body) {
        return disputes.openPartnerDispute(jwt.getSubject(), id, body);
    }

    @GetMapping("/partner/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerDisputeView> partnerDisputesAll(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return disputes.partnerDisputesAll(jwt.getSubject(), status);
    }

    @GetMapping("/partner/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<DisputeView> partnerDisputes(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return disputes.partnerDisputes(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ThreadMessageView> partnerDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.partnerDisputeMessages(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ThreadMessageView> partnerPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.partnerPostDisputeMessage(jwt.getSubject(), id, disputeId, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ThreadPhotoUpload> partnerRequestDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody RequestThreadPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.partnerRequestDisputePhoto(jwt.getSubject(), id, disputeId, body));
    }

    @PostMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ThreadPhotoView partnerConfirmDisputePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.partnerConfirmDisputePhoto(jwt.getSubject(), id, disputeId, photoId);
    }

    @GetMapping("/partner/booking-requests/{id}/disputes/{disputeId}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerDisputePhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId, @PathVariable UUID photoId) {
        return disputes.partnerDisputePhotoUrl(jwt.getSubject(), id, disputeId, photoId);
    }
}
