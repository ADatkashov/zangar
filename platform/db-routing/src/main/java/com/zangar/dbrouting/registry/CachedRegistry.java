package com.zangar.dbrouting.registry;

import com.zangar.dbrouting.RoutingException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.OptionalLong;
import java.util.UUID;
import java.util.concurrent.locks.ReentrantLock;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Last-known-good cache of a {@link RegistrySource}. A snapshot older than the cached one (by registry
 * version or by any route's routing version) is refused. While the source is down, cached routes are served
 * for at most {@code maxStaleness}; nothing is ever guessed. Stale writes are stopped by the shard fence.
 */
public final class CachedRegistry {
    private static final Logger LOG = LoggerFactory.getLogger(CachedRegistry.class);

    private final RegistrySource source;
    private final Duration ttl;
    private final Duration maxStaleness;
    private final Clock clock;
    private final ReentrantLock refreshing = new ReentrantLock();

    private volatile View view;
    private volatile boolean degraded;
    private Instant retryAfter = Instant.MIN;

    public CachedRegistry(RegistrySource source, Duration ttl, Duration maxStaleness, Clock clock) {
        this.source = source;
        this.ttl = ttl;
        this.maxStaleness = maxStaleness;
        this.clock = clock;
    }

    private record Key(String domain, UUID cityId) { }

    private record View(RegistrySnapshot snapshot, Map<Key, RegistrySnapshot.Route> routes,
                        Map<UUID, RegistrySnapshot.PhysicalShard> shards, Instant confirmedAt, Instant expiresAt) { }

    public record Lookup(RegistrySnapshot.Route route, RegistrySnapshot.PhysicalShard shard) { }

    public Lookup lookup(String domain, UUID cityId) {
        View current = current(false);
        Key key = new Key(domain, cityId);
        RegistrySnapshot.Route route = current.routes().get(key);
        if (route == null) {
            current = current(true);
            route = current.routes().get(key);
        }
        if (route == null) {
            throw new RoutingException.Unroutable("no route for domain=" + domain + " city=" + cityId);
        }
        RegistrySnapshot.PhysicalShard shard = current.shards().get(route.physicalShardId());
        if (shard == null || !shard.domain().equals(domain)) {
            throw new RoutingException.Unroutable("route points at no shard of domain " + domain);
        }
        return new Lookup(route, shard);
    }

    /** Called when a shard reports the cached route as stale: the next lookup reloads. */
    public void invalidate() {
        refreshing.lock();
        try {
            retryAfter = Instant.MIN;
            View current = view;
            if (current != null) {
                view = new View(current.snapshot(), current.routes(), current.shards(), current.confirmedAt(),
                        Instant.MIN);
            }
        } finally {
            refreshing.unlock();
        }
    }

    public boolean degraded() { return degraded; }

    public OptionalLong version() {
        View current = view;
        return current == null ? OptionalLong.empty() : OptionalLong.of(current.snapshot().version());
    }

    private View current(boolean force) {
        View current = view;
        if (!force && current != null && clock.instant().isBefore(current.expiresAt())) {
            return current;
        }
        return refresh(force);
    }

    private View refresh(boolean force) {
        View cached = view;
        if (!refreshing.tryLock()) {
            // A slow source must not stall traffic that a usable cached snapshot can serve.
            if (!force && cached != null && !cached.expiresAt().equals(Instant.MIN)
                    && !clock.instant().isAfter(cached.confirmedAt().plus(maxStaleness))) {
                return cached;
            }
            refreshing.lock();
        }
        try {
            return refreshLocked(force);
        } finally {
            refreshing.unlock();
        }
    }

    private View refreshLocked(boolean force) {
        Instant now = clock.instant();
        View current = view;
        if (!force && current != null && now.isBefore(current.expiresAt())) {
            return current;
        }
        Exception failure = null;
        if (now.isBefore(retryAfter)) {
            failure = new IllegalStateException("registry source failed recently");
        } else {
            try {
                view = load(current, now);
                degraded = false;
                return view;
            } catch (RuntimeException e) {
                failure = e;
                degraded = true;
                retryAfter = now.plus(ttl.dividedBy(2));
                LOG.warn("registry refresh failed: {}", e.toString());
            }
        }
        if (current == null) {
            throw new RoutingException.RegistryUnavailable("no registry snapshot was ever loaded", failure);
        }
        if (now.isAfter(current.confirmedAt().plus(maxStaleness))) {
            throw new RoutingException.RegistryUnavailable("cached registry exceeded max staleness", failure);
        }
        return current;
    }

    private View load(View current, Instant now) {
        if (current != null) {
            OptionalLong latest = source.currentVersion();
            if (latest.isPresent() && latest.getAsLong() == current.snapshot().version()) {
                return new View(current.snapshot(), current.routes(), current.shards(), now, now.plus(ttl));
            }
        }
        RegistrySnapshot snapshot = source.load();
        if (current != null && snapshot.version() < current.snapshot().version()) {
            throw new IllegalStateException("source returned an older registry version " + snapshot.version());
        }
        Map<Key, RegistrySnapshot.Route> routes = new HashMap<>();
        for (RegistrySnapshot.Route route : snapshot.routes()) {
            Key key = new Key(route.domain(), route.cityId());
            RegistrySnapshot.Route known = current == null ? null : current.routes().get(key);
            if (known != null && route.routingVersion() < known.routingVersion()) {
                throw new IllegalStateException("source returned an older routing version for " + key);
            }
            if (routes.put(key, route) != null) {
                throw new IllegalStateException("two routes for " + key);
            }
        }
        Map<UUID, RegistrySnapshot.PhysicalShard> shards = new HashMap<>();
        snapshot.shards().forEach(shard -> shards.put(shard.id(), shard));
        return new View(snapshot, routes, shards, now, now.plus(ttl));
    }
}
