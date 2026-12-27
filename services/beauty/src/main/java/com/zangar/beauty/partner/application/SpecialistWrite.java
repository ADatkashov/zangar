package com.zangar.beauty.partner.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record SpecialistWrite(@NotBlank @Size(max = 120) String name) {}
