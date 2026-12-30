package com.zangar.beauty.notifications.api.client;

import com.zangar.beauty.notifications.domain.Item;
import java.util.Comparator;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.notifications.application.NotificationFeedService;
import com.zangar.beauty.notifications.domain.Feed;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.IN_HANDLER)
public class ClientNotificationController {
    private final Shards shards;
    private final NotificationFeedService notifications;

    public ClientNotificationController(NotificationFeedService notifications, Shards shards) {
        this.shards = shards;
        this.notifications = notifications;
    }

    @GetMapping("/api/v1/me/notifications")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    Feed consumerFeed(@AuthenticationPrincipal Jwt jwt) {
        var feeds = shards.each(() -> notifications.consumerFeed(jwt));
        if (feeds.size() == 1) {
            return feeds.getFirst();
        }
        var items = feeds.stream().flatMap(f -> f.items().stream())
                .sorted(Comparator.comparing(Item::at, Comparator.reverseOrder())
                        .thenComparing(Item::id, Comparator.reverseOrder()))
                .limit(NotificationFeedService.LIMIT).toList();
        return new Feed(feeds.stream().mapToLong(Feed::unread).sum(), items);
    }

    @PostMapping("/api/v1/me/notifications/read")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> consumerRead(@AuthenticationPrincipal Jwt jwt) {
        shards.each(() -> {
            notifications.consumerRead(jwt);
            return "read";
        });
        return ResponseEntity.noContent().build();
    }
}
