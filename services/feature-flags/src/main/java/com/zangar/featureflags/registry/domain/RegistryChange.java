package com.zangar.featureflags.registry.domain;

/** One audited registry change: which table and row, how, by which database role. Row contents are not exposed. */
public record RegistryChange(long id, String table, String operation, String entity, String changedBy,
                             String changedAt) {}
