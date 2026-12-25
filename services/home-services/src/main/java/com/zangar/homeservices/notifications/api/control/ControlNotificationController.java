package com.zangar.homeservices.notifications.api.control;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.NotificationFeedService;
import com.zangar.homeservices.notifications.domain.Viewer;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Control: disputes opened and problems reported. */
@RestController
@RequestMapping("/api/v1")
class ControlNotificationController {
    private final NotificationFeedService notifications;

    ControlNotificationController(NotificationFeedService notifications) { this.notifications = notifications; }

    @GetMapping("/control/notifications")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Feed controlFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return notifications.feed(Viewer.CONTROL, jwt.getSubject(), beforeId);
    }

    @PostMapping("/control/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> controlRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.markRead(Viewer.CONTROL, jwt.getSubject());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/control/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> controlReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return notifications.markOneRead(Viewer.CONTROL, jwt.getSubject(), id)
                ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
