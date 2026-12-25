package com.zangar.beauty.media.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;

public record ImageSpec(
        @NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
        @NotNull @Min(1) @Max(2_097_152) Integer sizeBytes,
        @Pattern(regexp = "^[a-f0-9]{12}$") String revision) {}
