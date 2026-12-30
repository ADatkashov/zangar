package com.zangar.platformcore.cities.domain;

import java.util.UUID;

public record Region(UUID id, String countryCode, String code, String nameRu, String nameKk, String nameEn,
        int version) { }
