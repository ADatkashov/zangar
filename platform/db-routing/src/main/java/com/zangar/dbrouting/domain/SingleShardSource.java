package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.RegistrySource;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * What a domain service accepts while it cannot choose between shards: an expiring snapshot with exactly one
 * physical shard of its domain, holding every route of that domain. Anything else is refused as a whole. A pinned
 * shard code narrows a snapshot with several shards to that shard and the cities routed to it.
 */
final class SingleShardSource implements RegistrySource {
    /** Stands for "the service's shard" among the routes; no city has the nil id. */
    static final UUID OWN_SHARD = new UUID(0, 0);

    private final RegistrySource source;
    private final String domain;
    private final String pinnedShard;
    private final Clock clock;

    SingleShardSource(RegistrySource source, String domain, String pinnedShard, Clock clock) {
        this.source = source;
        this.domain = domain;
        this.pinnedShard = pinnedShard == null || pinnedShard.isBlank() ? null : pinnedShard;
        this.clock = clock;
    }

    @Override
    public RegistrySnapshot load() {
        RegistrySnapshot snapshot = source.load();
        if (snapshot.expiresAt() == null) {
            throw new RoutingException("registry snapshot has no expiry");
        }
        if (snapshot.expired(clock.instant())) {
            throw new RoutingException("registry snapshot expired at " + snapshot.expiresAt());
        }
        List<RegistrySnapshot.PhysicalShard> own = snapshot.shards().stream()
                .filter(s -> s.domain().equals(domain) && (pinnedShard == null || s.code().equals(pinnedShard)))
                .toList();
        if (own.size() != 1) {
            throw new RoutingException("expected exactly one shard of domain " + domain + ", found " + own.size());
        }
        RegistrySnapshot.PhysicalShard shard = own.getFirst();
        List<RegistrySnapshot.Route> routes = new ArrayList<>(
                snapshot.routes().stream().filter(r -> r.domain().equals(domain)).toList());
        if (routes.isEmpty()) {
            throw new RoutingException("registry snapshot has no route of domain " + domain);
        }
        if (pinnedShard != null) {
            routes.removeIf(r -> !r.physicalShardId().equals(shard.id()));
        } else if (routes.stream().anyMatch(r -> !r.physicalShardId().equals(shard.id()))) {
            throw new RoutingException("a route of domain " + domain + " points outside its only shard");
        }
        routes.add(new RegistrySnapshot.Route(domain, OWN_SHARD, shard.id(), shard.id(), 0, shard.state()));
        return new RegistrySnapshot(snapshot.version(), own, routes, snapshot.expiresAt());
    }
}
