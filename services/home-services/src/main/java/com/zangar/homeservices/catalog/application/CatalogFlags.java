package com.zangar.homeservices.catalog.application;

import jakarta.validation.constraints.NotNull;

/** Control's on/off curation of services and specialists. */
public final class CatalogFlags {
    private CatalogFlags() {}

    public record Featured(@NotNull Boolean featured) {}

    public record Verification(@NotNull Boolean verified) {}

    public record Restriction(@NotNull Boolean restricted) {}
}
