package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.RegistrySource;
import java.time.Clock;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * What a domain service accepts: an expiring snapshot whose routes all point at shards of its domain. A service that
 * cannot choose between shards takes exactly one shard; a pinned shard code narrows a snapshot with several to that
 * shard and the cities routed to it. A service that routes each request names its primary shard and takes them all.
 */
final class SingleShardSource implements RegistrySource {
    /** Stands for "the service's shard" among the routes; no city has the nil id. */
    static final UUID OWN_SHARD = new UUID(0, 0);

    private final RegistrySource source;
    private final String domain;
    private final String pinnedShard;
    private final String primaryShard;
    private final Clock clock;

    SingleShardSource(RegistrySource source, String domain, String pinnedShard, String primaryShard, Clock clock) {
        this.source = source;
        this.domain = domain;
        this.pinnedShard = pinnedShard == null || pinnedShard.isBlank() ? null : pinnedShard;
        this.primaryShard = primaryShard == null || primaryShard.isBlank() ? null : primaryShard;
        if (this.pinnedShard != null && this.primaryShard != null) {
            throw new RoutingException("a shard is either pinned or the primary of several, not both");
        }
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
        RegistrySnapshot.PhysicalShard shard = ownShard(own);
        List<RegistrySnapshot.Route> routes = new ArrayList<>(
                snapshot.routes().stream().filter(r -> r.domain().equals(domain)).toList());
        if (routes.isEmpty()) {
            throw new RoutingException("registry snapshot has no route of domain " + domain);
        }
        if (pinnedShard != null) {
            routes.removeIf(r -> !r.physicalShardId().equals(shard.id()));
        } else if (routes.stream().anyMatch(r -> own.stream().noneMatch(s -> s.id().equals(r.physicalShardId())))) {
            throw new RoutingException("a route of domain " + domain + " points outside its shards");
        }
        routes.add(new RegistrySnapshot.Route(domain, OWN_SHARD, shard.id(), shard.id(), 0, shard.state()));
        return new RegistrySnapshot(snapshot.version(), own, routes, snapshot.expiresAt());
    }

    /** The only shard, or the named primary of a service that chooses a shard per request. */
    private RegistrySnapshot.PhysicalShard ownShard(List<RegistrySnapshot.PhysicalShard> own) {
        if (primaryShard != null) {
            return own.stream().filter(s -> s.code().equals(primaryShard)).findFirst().orElseThrow(
                    () -> new RoutingException("the snapshot has no primary shard " + primaryShard));
        }
        if (own.size() != 1) {
            throw new RoutingException("expected exactly one shard of domain " + domain + ", found " + own.size());
        }
        return own.getFirst();
    }
}
