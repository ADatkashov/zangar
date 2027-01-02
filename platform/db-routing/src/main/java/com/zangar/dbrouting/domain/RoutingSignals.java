package com.zangar.dbrouting.domain;

import com.zangar.dbrouting.RoutingException;
import java.util.function.BiConsumer;

/**
 * Refused work, reported as (shard code or {@link #NO_SHARD}, reason). Reasons are a fixed set; no city, id or message
 * is passed. Without a listener nothing happens.
 */
public final class RoutingSignals {
    /** Shard tag of a failure that cannot be attributed to one shard. */
    public static final String NO_SHARD = "none";

    private volatile BiConsumer<String, String> listener = (shard, reason) -> { };

    public void listen(BiConsumer<String, String> meters) {
        this.listener = meters;
    }

    void record(String shard, String reason) {
        listener.accept(shard == null ? NO_SHARD : shard, reason);
    }

    /** Connection refusals are counted by the pools; everything else once, here. */
    <E extends RoutingException> E counted(String shard, E failure) {
        String reason = switch ((RoutingException) failure) {
            case RoutingException.ShardUnavailable unused -> null;
            case RoutingException.Unroutable unused -> "route_unroutable";
            case RoutingException.NotAvailable unused -> "route_not_available";
            case RoutingException.RegistryUnavailable unused -> "registry_unavailable";
            case RoutingException.StaleRoute unused -> "stale_route";
            case RoutingException.RouteContextViolation unused -> "context_violation";
            default -> "other";
        };
        if (reason != null) {
            record(shard, reason);
        }
        return failure;
    }
}
