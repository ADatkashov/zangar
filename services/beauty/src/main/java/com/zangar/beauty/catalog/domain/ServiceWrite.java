package com.zangar.beauty.catalog.domain;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.UUID;

public record ServiceWrite(
        UUID categoryId,
        @NotBlank @Size(max = 120) String titleRu,
        @Size(max = 120) String titleKk,
        @Size(max = 120) String titleEn,
        @Size(max = 500) String descriptionRu,
        @Size(max = 500) String descriptionKk,
        @Size(max = 500) String descriptionEn,
        @NotNull @Pattern(regexp = "fixed|from") String priceType,
        @NotNull @Min(0) @Max(100_000_000) Integer priceFromTenge,
        @NotNull @Min(5) @Max(480) Integer durationMinutes,
        @Min(0) @Max(60) Integer bufferMinutes,
        @NotNull Boolean active) {}
