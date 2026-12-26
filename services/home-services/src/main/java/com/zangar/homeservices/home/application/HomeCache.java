package com.zangar.homeservices.home.application;

import com.zangar.homeservices.home.application.HomeRows.Shared;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.function.Supplier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Short-lived in-process cache of the shared part of Home, per city and language. Control's changes clear it at once on the instance
 * that made them; the time to live bounds how stale another instance, or a partner's price edit, can be.
 */
@Component
public class HomeCache {
    private static final int MAX_ENTRIES = 200;

    private record Entry(Shared value, long expiresAt) {}

    private final Map<String, Entry> entries = new LinkedHashMap<>(16, 0.75f, true) {
        @Override protected boolean removeEldestEntry(Map.Entry<String, Entry> eldest) { return size() > MAX_ENTRIES; }
    };
    private final long ttlNanos;
    private long generation;

    HomeCache(@Value("${zangar.home.cache-ttl:PT30S}") Duration ttl) {
        this.ttlNanos = Math.max(0, ttl.toNanos());
    }

    Shared get(String key, Supplier<Shared> load) {
        if (ttlNanos == 0) return load.get();
        long seen;
        synchronized (entries) {
            Entry e = entries.get(key);
            if (e != null && System.nanoTime() - e.expiresAt() < 0) return e.value();
            seen = generation;
        }
        Shared value = load.get();
        synchronized (entries) {
            // A change made while this was loading must not be hidden behind the value read before it.
            if (seen == generation) entries.put(key, new Entry(value, System.nanoTime() + ttlNanos));
        }
        return value;
    }

    public void clear() {
        synchronized (entries) {
            generation++;
            entries.clear();
        }
    }
}
