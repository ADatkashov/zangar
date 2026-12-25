package com.zangar.beauty.partner.domain;

import java.util.UUID;

public record MeView(
        UUID id,
        String name,
        String photoUrl,
        UUID partnerId,
        String partnerName,
        String city,
        boolean active,
        boolean available,
        boolean verified,
        boolean restricted) {}
