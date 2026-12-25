package com.zangar.homeservices.geo.application.control;

import jakarta.validation.constraints.NotBlank;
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
}
