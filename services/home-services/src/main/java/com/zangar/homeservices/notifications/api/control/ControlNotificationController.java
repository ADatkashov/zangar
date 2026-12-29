package com.zangar.homeservices.notifications.api.control;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.NotificationFeedService;
import com.zangar.homeservices.notifications.domain.Viewer;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control: disputes opened and problems reported. */
@RestController
@RequestMapping("/api/v1")
class ControlNotificationController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final NotificationFeedService notifications;

    ControlNotificationController(NotificationFeedService notifications) { this.notifications = notifications; }

    @GetMapping("/control/notifications")
    @PreAuthorize(ORDERS_READ)
    Feed controlFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return notifications.feed(Viewer.CONTROL, jwt.getSubject(), beforeId);
    }

    @PostMapping("/control/notifications/read")
    @PreAuthorize(ORDERS_READ)
    ResponseEntity<Void> controlRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.markRead(Viewer.CONTROL, jwt.getSubject());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/control/notifications/{id}/read")
    @PreAuthorize(ORDERS_READ)
    ResponseEntity<Void> controlReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return notifications.markOneRead(Viewer.CONTROL, jwt.getSubject(), id)
                ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
