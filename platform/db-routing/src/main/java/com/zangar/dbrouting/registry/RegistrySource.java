package com.zangar.dbrouting.registry;

import java.util.OptionalLong;

/**
 * Where routing data comes from. Domain services use {@link SnapshotRegistrySource} and never connect to
 * the platform database (Constitution section 2); {@link JdbcRegistrySource} is for the platform owner.
 */
public interface RegistrySource {
    /** @throws RuntimeException when the registry cannot be read or verified */
    RegistrySnapshot load();

    /** Cheap change detection; empty when the source cannot tell without a full load. */
    default OptionalLong currentVersion() { return OptionalLong.empty(); }
}
