package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.RegistrySnapshot;
import com.zangar.dbrouting.registry.RegistrySource;
import java.time.Clock;
import java.util.List;

/**
 * What a domain service accepts while it cannot choose between shards: an expiring snapshot with exactly one
 * physical shard of its domain, holding every route of that domain. Anything else is refused as a whole.
 */
final class SingleShardSource implements RegistrySource {
    private final RegistrySource source;
    private final String domain;
    private final Clock clock;

    SingleShardSource(RegistrySource source, String domain, Clock clock) {
        this.source = source;
        this.domain = domain;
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
                .filter(s -> s.domain().equals(domain)).toList();
        if (own.size() != 1) {
            throw new RoutingException("expected exactly one shard of domain " + domain + ", found " + own.size());
        }
        if (snapshot.routes().stream()
                .anyMatch(r -> r.domain().equals(domain) && !r.physicalShardId().equals(own.getFirst().id()))) {
            throw new RoutingException("a route of domain " + domain + " points outside its only shard");
        }
        return new RegistrySnapshot(snapshot.version(), own,
                snapshot.routes().stream().filter(r -> r.domain().equals(domain)).toList(), snapshot.expiresAt());
    }
}
