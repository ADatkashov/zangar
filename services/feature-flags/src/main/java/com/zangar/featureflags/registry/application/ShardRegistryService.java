package com.zangar.featureflags.registry.application;

import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.featureflags.registry.domain.RegistryChange;
import com.zangar.featureflags.registry.domain.RegistryMigration;
import com.zangar.featureflags.registry.domain.RegistryOverview;
import com.zangar.featureflags.registry.infrastructure.ShardRegistryRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/** Reads of the registry: the operator overview and the signed per-domain snapshot the router consumes. */
@Service
public class ShardRegistryService {
    private static final int MAX_ROWS = 200;
    private final ShardRegistryRepository registry;

    ShardRegistryService(ShardRegistryRepository registry) {
        this.registry = registry;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public RegistryOverview overview() {
        var shards = registry.snapshot().shards().stream()
                .map(s -> new RegistryOverview.ShardView(s.code(), s.domain(), s.state().name(), s.poolMaxSize()))
                .toList();
        return new RegistryOverview(registry.version(), shards, registry.routes());
    }

    public List<RegistryChange> changes(int limit) {
        return registry.changes(Math.clamp(limit, 1, MAX_ROWS));
    }

    public List<RegistryMigration> migrations(int limit) {
        return registry.migrations(Math.clamp(limit, 1, MAX_ROWS));
    }

    /**
     * The document {@code SnapshotRegistrySource} reads: one domain only, versioned, HMAC signed, secret references
     * only, unusable after {@code ttl}. An unregistered domain is an error, not an empty snapshot.
     */
    public String signedSnapshot(String domain, String signingKey, Duration ttl) {
        SnapshotCodec codec = new SnapshotCodec(signingKey);
        if (!registry.domainExists(domain)) {
            throw new IllegalArgumentException("unknown business domain: " + domain);
        }
        return codec.encode(SnapshotCodec.forDomain(registry.snapshot(), domain).expiringAt(Instant.now().plus(ttl)));
    }
}
