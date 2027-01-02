package com.zangar.dbrouting.admin;

import com.zangar.dbrouting.registry.RegistrySnapshot.PhysicalShard;
import javax.sql.DataSource;

/**
 * Privileged connection to a shard for orchestration (fences, copies). It normally uses other credentials
 * than the runtime pools.
 */
@FunctionalInterface
public interface ShardConnector {
    DataSource connect(PhysicalShard shard);
}
