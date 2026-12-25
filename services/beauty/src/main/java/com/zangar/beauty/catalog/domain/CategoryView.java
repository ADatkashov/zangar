package com.zangar.beauty.catalog.domain;

import java.util.UUID;

public record CategoryView(UUID id, String code, String title, int sortOrder) {}
