package com.zangar.beauty.ratelimit.application;

import java.time.Clock;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;

/**
 * Fixed one-minute windows kept in memory: each instance counts on its own, so with several instances the real
 * limit is a multiple. A full table lets new callers through instead of locking everybody out.
 */
@Component
public class RateLimiter {
    private static final long WINDOW_SECONDS = 60;
    private static final int MAX_KEYS = 20_000;

    private record Window(long number, int used) {}

    private final Map<String, Window> windows = new ConcurrentHashMap<>();
    private final Clock clock;

    public RateLimiter(Clock clock) {
        this.clock = clock;
    }

    /** Zero when the call is allowed, otherwise the seconds until the caller may try again. */
    public long retryAfterSeconds(String key, int perMinute) {
        long now = clock.instant().getEpochSecond();
        long number = now / WINDOW_SECONDS;
        if (windows.size() >= MAX_KEYS) {
            windows.values().removeIf(window -> window.number() != number);
            if (windows.size() >= MAX_KEYS && !windows.containsKey(key)) return 0;
        }
        Window window = windows.merge(key, new Window(number, 1),
                (old, first) -> old.number() == number ? new Window(number, old.used() + 1) : first);
        return window.used() <= perMinute ? 0 : WINDOW_SECONDS - now % WINDOW_SECONDS;
    }
}
