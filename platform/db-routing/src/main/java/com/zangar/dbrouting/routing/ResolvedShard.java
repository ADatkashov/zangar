package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.registry.RegistrySnapshot;

/** A route resolved at one routing version; immutable for the duration of an operation. */
public record ResolvedShard(RouteKey key, RegistrySnapshot.PhysicalShard shard, long routingVersion) { }
