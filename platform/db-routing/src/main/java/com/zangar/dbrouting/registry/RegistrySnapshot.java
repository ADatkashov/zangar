package com.zangar.dbrouting.registry;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Immutable, versioned view of the routing registry. It contains secret references only. An exported snapshot
 * carries {@code expiresAt} inside the signed payload; after that moment it routes nothing. Null means the view was
 * read from the registry itself and does not expire.
 */
public record RegistrySnapshot(long version, List<PhysicalShard> shards, List<Route> routes, Instant expiresAt) {
    public RegistrySnapshot {
        shards = List.copyOf(shards);
        routes = List.copyOf(routes);
    }

    public RegistrySnapshot(long version, List<PhysicalShard> shards, List<Route> routes) {
        this(version, shards, routes, null);
    }

    public RegistrySnapshot expiringAt(Instant moment) {
        return new RegistrySnapshot(version, shards, routes, moment);
    }

    public boolean expired(Instant now) {
        return expiresAt != null && !now.isBefore(expiresAt);
    }

    public record PhysicalShard(UUID id, String domain, String code, String jdbcUrl, String usernameRef,
                                String passwordRef, int poolMaxSize, ShardState state) { }

    public record Route(String domain, UUID cityId, UUID logicalShardId, UUID physicalShardId,
                        long routingVersion, ShardState state) { }
}
