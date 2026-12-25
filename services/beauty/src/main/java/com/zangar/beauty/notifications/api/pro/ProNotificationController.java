package com.zangar.beauty.notifications.api.pro;

import com.zangar.beauty.notifications.application.NotificationFeedService;
import com.zangar.beauty.notifications.domain.Feed;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ProNotificationController {
    private final NotificationFeedService notifications;

    public ProNotificationController(NotificationFeedService notifications) {
        this.notifications = notifications;
    }

    @GetMapping("/api/v1/pro/notifications")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Feed proFeed(@AuthenticationPrincipal Jwt jwt) {
        return notifications.proFeed(jwt);
    }

    @PostMapping("/api/v1/pro/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> proRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.proRead(jwt);
        return ResponseEntity.noContent().build();
    }
}
