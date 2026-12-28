package com.zangar.beauty.salon.domain;

import java.util.List;

public record SalonPage(String city, int total, List<SalonCard> items, boolean hasNext) {}
