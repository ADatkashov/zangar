package com.zangar.homeservices.orders.api;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.orders.application.OrderDtos.*;
import com.zangar.homeservices.orders.application.OrdersService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's order list, history, documents and review photos. Identity comes only from the token; every call is scoped to it. */
@RestController
@RequestMapping("/api/v1")
class OrdersControllers {
    private final OrdersService service;

    OrdersControllers(OrdersService service) { this.service = service; }

    @GetMapping("/me/orders")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    OrderPage orders(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "active") String tab, @RequestParam(required = false) String q,
                     @RequestParam(defaultValue = "20") int limit, @RequestParam(required = false) String cursor,
                     @RequestParam(defaultValue = "ru") String lang) {
        return service.list(jwt.getSubject(), tab, q, limit, cursor, lang);
    }

    @GetMapping("/me/orders/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    OrderDetail order(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang) {
        return service.detail(jwt.getSubject(), id, lang);
    }

    @GetMapping("/me/orders/{id}/documents")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<OrderDocument> documents(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.documents(jwt.getSubject(), id); }

    @GetMapping("/me/orders/{id}/documents/estimate")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    EstimateDocument estimate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang) {
        return service.estimate(jwt.getSubject(), id, lang);
    }

    // ---- review photos (separate from the master's evidence and from the customer's problem photos) ------------------

    @PostMapping("/me/review-photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewPhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody RequestReviewPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.requestPhoto(jwt.getSubject(), body));
    }

    @PostMapping("/me/review-photos/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewPhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.confirmPhoto(jwt.getSubject(), id); }

    @DeleteMapping("/me/review-photos/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> deletePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.deletePhoto(jwt.getSubject(), id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me/review-photos/{id}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl ownPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.ownPhotoUrl(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/review/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl reviewPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.reviewPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/control/reviews/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<PhotoViewUrl> controlReviewPhoto(@PathVariable UUID id, @PathVariable UUID photoId) {
        return ResponseEntity.ok().cacheControl(org.springframework.http.CacheControl.noStore())
                .body(service.controlReviewPhoto(id, photoId));
    }
}
