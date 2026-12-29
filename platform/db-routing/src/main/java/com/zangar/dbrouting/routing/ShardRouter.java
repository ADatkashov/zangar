package com.zangar.dbrouting.routing;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.ShardState;

/** Resolves a route key to exactly one shard, or fails. There is no default and no fallback shard. */
public final class ShardRouter {
    private final CachedRegistry registry;

    public ShardRouter(CachedRegistry registry) {
        this.registry = registry;
    }

    public ResolvedShard resolve(RouteKey key, Access access) {
        CachedRegistry.Lookup found = registry.lookup(key.domain(), key.cityId());
        ShardState route = found.route().state();
        ShardState shard = found.shard().state();
        boolean allowed = access == Access.WRITE ? route.writable() && shard.writable()
                : route.readable() && shard.readable();
        if (!allowed) {
            throw new RoutingException.NotAvailable(access + " is not allowed: domain=" + key.domain()
                    + " city=" + key.cityId() + " route=" + route + " shard=" + shard);
        }
        return new ResolvedShard(key, found.shard(), found.route().routingVersion());
    }

    public void invalidate() {
        registry.invalidate();
    }
}
