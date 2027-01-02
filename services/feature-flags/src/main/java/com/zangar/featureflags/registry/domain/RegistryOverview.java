package com.zangar.featureflags.registry.domain;

import java.util.List;

/** Operator view of the shard registry. Deliberately without database URLs and secret references. */
public record RegistryOverview(long version, List<ShardView> shards, List<RouteView> routes) {
    public record ShardView(String code, String domain, String state, int poolMaxSize) {}

    public record RouteView(String domain, String cityId, String citySlug, String logicalShard, String physicalShard,
                            long routingVersion, String state, String updatedAt) {}
}
