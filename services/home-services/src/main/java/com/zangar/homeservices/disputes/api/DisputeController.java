package com.zangar.homeservices.disputes.api;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.disputes.application.DisputeService;
import com.zangar.homeservices.disputes.application.DisputeViews.*;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class DisputeController {
    private final DisputeService disputes;

    DisputeController(DisputeService disputes) {
        this.disputes = disputes;
    }

    @GetMapping("/partner/disputes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PartnerDisputeView> partnerDisputesAll(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String status) {
        return disputes.partnerDisputesAll(jwt.getSubject(), status);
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

    @PostMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<DisputeView> openDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody OpenDispute body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(disputes.openDispute(jwt.getSubject(), id, body));
    }

    @GetMapping("/booking-requests/{id}/disputes")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<DisputeView> consumerDisputes(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return disputes.consumerDisputes(jwt.getSubject(), id); }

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

    @GetMapping("/control/disputes")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlDisputeView> controlDisputes() { return disputes.controlDisputes(); }

    @PostMapping("/control/disputes/{id}/resolve")
    @PreAuthorize("hasAuthority('ROLE_control')")
    DisputeView resolveDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ResolveDispute body) {
        return disputes.resolveDispute(jwt.getSubject(), id, body);
    }

    // ---- dispute threads --------------------------------------------------------------------------------------------

    @GetMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ThreadMessageView> consumerDisputeMessages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.consumerDisputeMessages(jwt.getSubject(), id, disputeId);
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadMessageView> consumerPostDisputeMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId,
                                                                  @Valid @RequestBody ThreadMessageInput body) {
        var r = disputes.postDisputeMessage(jwt.getSubject(), "consumer", id, disputeId, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @PostMapping("/booking-requests/{id}/disputes/{disputeId}/cancel")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    DisputeView cancelDispute(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID disputeId) {
        return disputes.cancelDispute(jwt.getSubject(), id, disputeId);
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
        var r = disputes.postDisputeMessage(jwt.getSubject(), "control", null, id, body);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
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

    @GetMapping("/control/disputes/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlDisputePhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) {
        return disputes.controlDisputePhotoUrl(id, photoId);
    }
}
