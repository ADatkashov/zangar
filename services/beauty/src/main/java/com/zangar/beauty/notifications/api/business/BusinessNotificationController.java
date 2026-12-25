package com.zangar.beauty.notifications.api.business;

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
public class BusinessNotificationController {
    private final NotificationFeedService notifications;

    public BusinessNotificationController(NotificationFeedService notifications) {
        this.notifications = notifications;
    }

    @GetMapping("/api/v1/partner/notifications")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Feed partnerFeed(@AuthenticationPrincipal Jwt jwt) {
        return notifications.partnerFeed(jwt);
    }

    @PostMapping("/api/v1/partner/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> partnerRead(@AuthenticationPrincipal Jwt jwt) {
        notifications.partnerRead(jwt);
        return ResponseEntity.noContent().build();
    }
}
