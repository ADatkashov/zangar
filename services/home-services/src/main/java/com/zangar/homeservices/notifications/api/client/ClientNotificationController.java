package com.zangar.homeservices.notifications.api.client;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.NotificationFeedService;
import com.zangar.homeservices.notifications.domain.Viewer;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** The customer's notifications. */
@RestController
@RequestMapping("/api/v1")
class ClientNotificationController {
    private final NotificationFeedService notifications;

    ClientNotificationController(NotificationFeedService notifications) { this.notifications = notifications; }

    @GetMapping("/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return notifications.feed(Viewer.CLIENT, jwt.getSubject(), beforeId);
    }

    @PostMapping("/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.markRead(Viewer.CLIENT, jwt.getSubject());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/me/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return notifications.markOneRead(Viewer.CLIENT, jwt.getSubject(), id)
                ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
