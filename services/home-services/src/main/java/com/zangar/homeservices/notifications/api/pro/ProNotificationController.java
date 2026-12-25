package com.zangar.homeservices.notifications.api.pro;

import com.zangar.homeservices.notifications.application.FeedModels.Feed;
import com.zangar.homeservices.notifications.application.NotificationFeedService;
import com.zangar.homeservices.notifications.domain.Viewer;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Pro: assignments and everything the partner, the customer, Control or the system did on the specialist's jobs. */
@RestController
@RequestMapping("/api/v1")
class ProNotificationController {
    private final NotificationFeedService notifications;

    ProNotificationController(NotificationFeedService notifications) { this.notifications = notifications; }

    @GetMapping("/pro/notifications")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Feed proFeed(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "9223372036854775807") long beforeId) {
        return notifications.feed(Viewer.PRO, jwt.getSubject(), beforeId);
    }

    @PostMapping("/pro/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.markRead(Viewer.PRO, jwt.getSubject());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/pro/notifications/{id}/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proReadOne(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return notifications.markOneRead(Viewer.PRO, jwt.getSubject(), id)
                ? ResponseEntity.noContent().build() : ResponseEntity.notFound().build();
    }
}
