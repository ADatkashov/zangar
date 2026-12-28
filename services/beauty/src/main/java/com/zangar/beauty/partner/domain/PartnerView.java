package com.zangar.beauty.partner.domain;

import java.math.BigDecimal;
import java.util.UUID;

public record PartnerView(
        UUID id,
        String name,
        String city,
        String addressText,
        BigDecimal latitude,
        BigDecimal longitude,
        String logoUrl,
        String timezone,
        boolean active,
        boolean suspended) {}
