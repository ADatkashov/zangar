package com.zangar.homeservices.web;

import java.util.List;

/** A bounded page of Control list rows: {@code total} counts every row matching the filters. */
public record ControlPage<T>(long total, List<T> items) {}
