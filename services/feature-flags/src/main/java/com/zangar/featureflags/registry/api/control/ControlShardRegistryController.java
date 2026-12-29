package com.zangar.featureflags.registry.api.control;

import com.zangar.featureflags.registry.application.ShardRegistryService;
import com.zangar.featureflags.registry.domain.RegistryChange;
import com.zangar.featureflags.registry.domain.RegistryMigration;
import com.zangar.featureflags.registry.domain.RegistryOverview;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Read only. The registry is changed by orchestration tooling with its own database role, never over HTTP. */
@RestController
@PreAuthorize("hasAuthority('ROLE_control') and @registryReaders.can(authentication)")
public class ControlShardRegistryController {
    private final ShardRegistryService registry;

    ControlShardRegistryController(ShardRegistryService registry) {
        this.registry = registry;
    }

    @GetMapping("/api/v1/control/shard-registry")
    RegistryOverview overview() {
        return registry.overview();
    }

    @GetMapping("/api/v1/control/shard-registry/changes")
    List<RegistryChange> changes(@RequestParam(defaultValue = "50") int limit) {
        return registry.changes(limit);
    }

    @GetMapping("/api/v1/control/shard-registry/migrations")
    List<RegistryMigration> migrations(@RequestParam(defaultValue = "50") int limit) {
        return registry.migrations(limit);
    }
}
