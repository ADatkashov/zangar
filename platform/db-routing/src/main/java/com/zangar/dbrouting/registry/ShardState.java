package com.zangar.dbrouting.registry;

/** State of a physical shard or of a city route. */
public enum ShardState {
    ACTIVE(true, true),
    READ_ONLY(true, false),
    /** Serves the cities it already has, accepts no new ones. */
    DRAINING(true, true),
    MIGRATING(true, false),
    MAINTENANCE(false, false),
    UNAVAILABLE(false, false),
    DISABLED(false, false);

    private final boolean readable;
    private final boolean writable;

    ShardState(boolean readable, boolean writable) {
        this.readable = readable;
        this.writable = writable;
    }

    public boolean readable() { return readable; }

    public boolean writable() { return writable; }
}
