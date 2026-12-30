package com.zangar.homeservices.realtime.application;

import java.time.Duration;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/** Limits of the realtime channel. Every value has a safe default; none is a secret. */
@ConfigurationProperties("zangar.realtime")
public record RealtimeProperties(
        @DefaultValue("500") int maxSessions,
        @DefaultValue("50") int maxUnauthenticatedSessions,
        @DefaultValue("8") int maxSessionsPerSubject,
        @DefaultValue("PT10S") Duration connectTimeout,
        @DefaultValue("PT10S") Duration viewerTtl,
        @DefaultValue("PT24H") Duration retention,
        @DefaultValue("500") int replayLimit,
        @DefaultValue("") List<String> allowedOrigins) {}
