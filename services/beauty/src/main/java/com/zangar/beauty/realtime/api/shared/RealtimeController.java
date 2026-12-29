package com.zangar.beauty.realtime.api.shared;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.realtime.application.SignalReplay;
import com.zangar.beauty.realtime.domain.SignalPage;
import com.zangar.beauty.realtime.domain.Audience;
import com.zangar.beauty.security.TenantAccess;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** One change feed per app; the path fixes the audience, the token fixes whose rows are seen. */
@RestController
@Routed(Routed.By.IN_HANDLER)
public class RealtimeController {
    private final SignalReplay replay;
    private final TenantAccess tenants;

    private final ShardedSignals shardedSignals;

    public RealtimeController(SignalReplay replay, TenantAccess tenants, ShardedSignals shardedSignals) {
        this.shardedSignals = shardedSignals;
        this.replay = replay;
        this.tenants = tenants;
    }

    @GetMapping("/api/v1/consumer/realtime/events")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    SignalPage consumer(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String cursor) {
        return shardedSignals.consumer(jwt.getSubject(), cursor);
    }

    @GetMapping("/api/v1/partner/realtime/events")
    @Routed(Routed.By.MEMBER)
    @PreAuthorize("hasAuthority('ROLE_business')")
    SignalPage partner(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String cursor) {
        return replay.since(Audience.PARTNER, tenants.partnerOf(jwt).id(), cursor);
    }

    @GetMapping("/api/v1/pro/realtime/events")
    @Routed(Routed.By.SPECIALIST)
    @PreAuthorize("hasAuthority('ROLE_pro')")
    SignalPage pro(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String cursor) {
        return replay.since(Audience.SPECIALIST, tenants.specialistOf(jwt).id(), cursor);
    }
}
