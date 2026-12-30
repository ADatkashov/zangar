package com.zangar.homeservices.catalog.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;

/** Control's on/off curation of services and specialists. */
public final class CatalogFlags {
    private CatalogFlags() {}

    public record Featured(@NotNull Boolean featured) {}

    public record Verification(@NotNull Boolean verified) {}

    public record Restriction(@NotNull Boolean restricted, @NotBlank @Size(max = 500) String reason,
                              @Size(max = 500) String partyNote, OffsetDateTime expiresAt) {}
}
