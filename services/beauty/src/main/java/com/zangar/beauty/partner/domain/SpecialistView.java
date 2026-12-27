package com.zangar.beauty.partner.domain;

import java.util.UUID;

public record SpecialistView(
        UUID id,
        UUID partnerId,
        String name,
        String photoUrl,
        boolean active,
        boolean available,
        boolean verified,
        boolean restricted) {}
