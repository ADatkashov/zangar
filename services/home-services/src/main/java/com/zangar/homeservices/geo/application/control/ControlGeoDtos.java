package com.zangar.homeservices.geo.application.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control geography: districts (101), zones (099, 100) and coverage. */
public final class ControlGeoDtos {
    private ControlGeoDtos() {}

    public record DistrictInput(@NotBlank @Pattern(regexp = "[a-z][a-z-]{1,39}") String city,
                         @NotBlank @Size(max = 80) String nameRu, @NotBlank @Size(max = 80) String nameKk,
                         @NotBlank @Size(max = 80) String nameEn, Boolean active) {}

    public record District(UUID id, String city, String nameRu, String nameKk, String nameEn, boolean active) {}

    public record Vertex(@NotNull Double lat, @NotNull Double lon) {}

    public record ZoneDistrictLink(@NotNull UUID districtId, Boolean partial) {}

    /** The city cannot change on update. Without {@code allCategories} at least one category is required. */
    public record ZoneInput(@NotBlank @Pattern(regexp = "[a-z][a-z-]{1,39}") String city, @NotBlank @Size(max = 80) String name,
                     @Pattern(regexp = "#[0-9A-Fa-f]{6}") String color, Boolean active, Boolean allCategories,
                     @Size(max = 50) List<@NotNull UUID> categoryIds,
                     @Size(max = 50) List<@Valid @NotNull ZoneDistrictLink> districts,
                     @NotNull @Size(min = 3, max = 200) List<@Valid @NotNull Vertex> polygon) {}

    public record ZoneDistrict(UUID districtId, String nameRu, boolean partial) {}

    public record Zone(UUID id, String city, String name, String color, boolean active, boolean allCategories, BigDecimal areaKm2,
                List<Vertex> polygon, List<UUID> categoryIds, List<ZoneDistrict> districts, OffsetDateTime updatedAt) {}

    public record ZonePage(long total, long active, long inactive, List<Zone> items) {}

    public record CoverageRow(UUID districtId, String nameRu, String nameKk, String nameEn, boolean active, double coveragePercent,
                       boolean partialOnly, long services, long specialists, long companies, long orders) {}

    public record CoverageSummary(long districts, long services, double averageCoveragePercent, long specialists, long companies) {}

    public record Coverage(String city, int days, CoverageSummary summary, long total, List<CoverageRow> items) {}
}
