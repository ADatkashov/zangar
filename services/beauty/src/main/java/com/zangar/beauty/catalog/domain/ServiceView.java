package com.zangar.beauty.catalog.domain;

import java.math.BigDecimal;
import java.util.UUID;

public record ServiceView(
        UUID id,
        UUID partnerId,
        String partnerName,
        String city,
        String addressText,
        BigDecimal latitude,
        BigDecimal longitude,
        String imageUrl,
        UUID categoryId,
        String categoryCode,
        String title,
        String description,
        String priceType,
        int priceFromTenge,
        String currency,
        int durationMinutes,
        int bufferMinutes,
        boolean active,
        boolean suspended) {}
