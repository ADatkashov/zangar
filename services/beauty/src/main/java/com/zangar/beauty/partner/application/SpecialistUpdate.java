package com.zangar.beauty.partner.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record SpecialistUpdate(@NotBlank @Size(max = 120) String name, @NotNull Boolean active) {}
