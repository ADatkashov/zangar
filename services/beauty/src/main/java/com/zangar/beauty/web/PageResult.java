package com.zangar.beauty.web;

import java.util.List;

/** One page of a Control list. */
public record PageResult<T>(long total, List<T> items, boolean hasNext) {}
