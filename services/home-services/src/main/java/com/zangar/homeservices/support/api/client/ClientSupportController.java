package com.zangar.homeservices.support.api.client;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.booking.application.Dtos.RequestThreadPhoto;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageInput;
import com.zangar.homeservices.booking.application.Dtos.ThreadMessageView;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoUpload;
import com.zangar.homeservices.booking.application.Dtos.ThreadPhotoView;
import com.zangar.homeservices.support.application.SupportModels.SupportInput;
import com.zangar.homeservices.support.application.SupportModels.SupportView;
import com.zangar.homeservices.support.application.SupportPhotoService;
import com.zangar.homeservices.support.application.SupportRequestService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** A customer's own support requests, threads and attachments. */
@RestController
class ClientSupportController {
    private final SupportRequestService requests;
    private final SupportPhotoService photos;

    ClientSupportController(SupportRequestService requests, SupportPhotoService photos) {
        this.requests = requests;
        this.photos = photos;
    }

    @GetMapping("/api/v1/me/support-requests")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<SupportView> mine(@AuthenticationPrincipal Jwt jwt) { return requests.mine(jwt.getSubject()); }

    /** Create by client-generated id; the same id again returns the stored request (201 first time, 200 on retry). */
    @PutMapping("/api/v1/me/support-requests/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<SupportView> create(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SupportInput in) {
        var r = requests.create(jwt.getSubject(), id, in);
        return ResponseEntity.status(r.created() ? HttpStatus.CREATED : HttpStatus.OK).body(r.view());
    }

    @GetMapping("/api/v1/me/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ThreadMessageView> messages(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return requests.messages(jwt.getSubject(), id); }

    @PostMapping("/api/v1/me/support-requests/{id}/messages")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ThreadMessageView> postMessage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ThreadMessageInput in) {
        var r = requests.postMessage(jwt.getSubject(), "consumer", id, in);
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
}
