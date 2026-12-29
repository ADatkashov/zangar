package com.zangar.dbrouting.registry;

import java.util.List;
import java.util.UUID;

/** Immutable, versioned view of the routing registry. It contains secret references only. */
public record RegistrySnapshot(long version, List<PhysicalShard> shards, List<Route> routes) {
    public RegistrySnapshot {
        shards = List.copyOf(shards);
        routes = List.copyOf(routes);
    }

    public record PhysicalShard(UUID id, String domain, String code, String jdbcUrl, String usernameRef,
                                String passwordRef, int poolMaxSize, ShardState state) { }

    public record Route(String domain, UUID cityId, UUID logicalShardId, UUID physicalShardId,
                        long routingVersion, ShardState state) { }
}
