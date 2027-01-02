package com.zangar.featureflags.registry.domain;

/**
 * One city move between logical shards. The free-text step journal is not exposed. {@code finishedAt} is null while the
 * migration is not finished.
 */
public record RegistryMigration(String id, String domain, String citySlug, String sourceShard, String targetShard,
                                String status, String startedAt, String finishedAt) {}
