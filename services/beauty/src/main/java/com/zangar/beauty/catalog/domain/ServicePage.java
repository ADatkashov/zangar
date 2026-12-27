package com.zangar.beauty.catalog.domain;

import java.util.List;

public record ServicePage(String city, long total, List<ServiceView> items, boolean hasMore) {}
