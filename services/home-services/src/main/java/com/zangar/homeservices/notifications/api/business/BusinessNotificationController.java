package com.zangar.homeservices.notifications.api.business;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.NotificationFeedService;
import com.zangar.homeservices.notifications.domain.Viewer;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Business: new requests and everything the customer, the specialist, Control or the system did on the partner's requests. */
@RestController
@RequestMapping("/api/v1")
class BusinessNotificationController {
    private final NotificationFeedService notifications;

    BusinessNotificationController(NotificationFeedService notifications) { this.notifications = notifications; }

    @GetMapping("/partner/notifications")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Feed partnerFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return notifications.feed(Viewer.BUSINESS, jwt.getSubject(), beforeId);
    }

    @PostMapping("/partner/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.markRead(Viewer.BUSINESS, jwt.getSubject());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/partner/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return notifications.markOneRead(Viewer.BUSINESS, jwt.getSubject(), id)
                ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
