package com.zangar.beauty.partner.application;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;

public record PartnerCreate(
        @NotBlank @Size(max = 120) String name,
        @NotBlank @Pattern(regexp = "[a-z][a-z-]{1,39}") String city,
        @Size(max = 240) String addressText,
        @DecimalMin("-90") @DecimalMax("90") BigDecimal latitude,
        @DecimalMin("-180") @DecimalMax("180") BigDecimal longitude,
        @Size(max = 64) String timezone,
        @NotBlank @Size(max = 128) String memberSubject) {}
