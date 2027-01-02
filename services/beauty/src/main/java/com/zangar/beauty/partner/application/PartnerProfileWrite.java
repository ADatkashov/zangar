package com.zangar.beauty.partner.application;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;

/** The fields a salon may change itself; city and timezone stay as registered. */
public record PartnerProfileWrite(
        @NotBlank @Size(max = 120) String name,
        @Size(max = 240) String addressText,
        @DecimalMin("-90") @DecimalMax("90") BigDecimal latitude,
        @DecimalMin("-180") @DecimalMax("180") BigDecimal longitude) {}
