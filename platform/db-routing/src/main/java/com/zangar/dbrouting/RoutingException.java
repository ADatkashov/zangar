package com.zangar.dbrouting;

/** Base of every routing failure. Callers never receive a connection to another shard or domain instead. */
public class RoutingException extends RuntimeException {
    public RoutingException(String message) { super(message); }

    public RoutingException(String message, Throwable cause) { super(message, cause); }

    /** The (domain, city) pair or its shard is unknown to the registry. */
    public static final class Unroutable extends RoutingException {
        public Unroutable(String message) { super(message); }
    }

    /** The route exists but its state forbids the requested access. */
    public static final class NotAvailable extends RoutingException {
        public NotAvailable(String message) { super(message); }
    }

    /** The shard cannot be reached. */
    public static final class ShardUnavailable extends RoutingException {
        public ShardUnavailable(String message, Throwable cause) { super(message, cause); }
    }

    /** No usable registry snapshot: none was ever loaded, or the cached one is too old. */
    public static final class RegistryUnavailable extends RoutingException {
        public RegistryUnavailable(String message, Throwable cause) { super(message, cause); }
    }

    /** The shard rejected the operation because the routing version is stale or the city is fenced. */
    public static final class StaleRoute extends RoutingException {
        public StaleRoute(String message, Throwable cause) { super(message, cause); }
    }

    /** An attempt to change the pinned route inside an active transaction, or to work without a route. */
    public static final class RouteContextViolation extends RoutingException {
        public RouteContextViolation(String message) { super(message); }
    }
}
