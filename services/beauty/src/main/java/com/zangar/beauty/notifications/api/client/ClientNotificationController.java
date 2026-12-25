package com.zangar.beauty.notifications.api.client;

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
public class ClientNotificationController {
    private final NotificationFeedService notifications;

    public ClientNotificationController(NotificationFeedService notifications) {
        this.notifications = notifications;
    }

    @GetMapping("/api/v1/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt) {
        return notifications.consumerFeed(jwt);
    }

    @PostMapping("/api/v1/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.consumerRead(jwt);
        return ResponseEntity.noContent().build();
    }
}
