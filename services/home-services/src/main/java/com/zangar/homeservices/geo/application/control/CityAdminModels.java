package com.zangar.homeservices.geo.application.control;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** The Control city directory: what it returns and what an update carries. */
public final class CityAdminModels {
    private CityAdminModels() {}

    public record CityAdminView(String slug, String nameRu, String nameKk, String nameEn, boolean active,
                                Double centerLat, Double centerLon, Double south, Double west, Double north, Double east) {}

    public record CityInput(@NotBlank @Size(max = 120) String nameRu,
                            @NotBlank @Size(max = 120) String nameKk,
                            @NotBlank @Size(max = 120) String nameEn,
                            Boolean active, Double centerLat, Double centerLon,
                            Double south, Double west, Double north, Double east) {}

    /** A new city: its slug is permanent, and it stays hidden from clients unless {@code active} is true. */
    public record CityCreate(@NotNull @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String slug,
                             @NotBlank @Size(max = 120) String nameRu,
                             @NotBlank @Size(max = 120) String nameKk,
                             @NotBlank @Size(max = 120) String nameEn,
                             Boolean active, Double centerLat, Double centerLon,
                             Double south, Double west, Double north, Double east) {}
}
