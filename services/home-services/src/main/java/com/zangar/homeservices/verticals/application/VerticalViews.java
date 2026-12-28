package com.zangar.homeservices.verticals.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;

/** Verticals as the client app and Control see them. api/openapi.yaml is the contract. */
public final class VerticalViews {
    private VerticalViews() {}

    /** One direction offered in a city, localized. {@code icon} is a key the app maps to its own artwork. */
    public record Vertical(String code, String title, String subtitle, String icon) {}

    public record Verticals(List<Vertical> items) {}

    /** The stored settings; an empty {@code cities} means every city. */
    public record VerticalSettings(String code, boolean enabled, int sortOrder, List<String> cities, String titleRu, String titleKk,
                                   String titleEn, String subtitleRu, String subtitleKk, String subtitleEn, String icon,
                                   String updatedAt) {}

    public record VerticalList(List<VerticalSettings> items) {}

    /** A full replacement of one vertical's settings. */
    public record VerticalInput(@NotNull Boolean enabled, @NotNull @Min(0) @Max(1000) Integer sortOrder,
                                @NotNull @Size(max = 100) List<@NotBlank String> cities,
                                @NotBlank @Size(max = 60) String titleRu, @NotBlank @Size(max = 60) String titleKk,
                                @NotBlank @Size(max = 60) String titleEn, @NotBlank @Size(max = 120) String subtitleRu,
                                @NotBlank @Size(max = 120) String subtitleKk, @NotBlank @Size(max = 120) String subtitleEn,
                                @NotNull @Pattern(regexp = "[a-z][a-z0-9_]{0,39}") String icon) {}
}
