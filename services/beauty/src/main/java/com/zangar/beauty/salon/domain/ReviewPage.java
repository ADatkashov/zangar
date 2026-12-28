package com.zangar.beauty.salon.domain;

import java.math.BigDecimal;
import java.util.List;

public record ReviewPage(BigDecimal ratingAverage, int total, List<PublicReview> items, boolean hasNext) {}
