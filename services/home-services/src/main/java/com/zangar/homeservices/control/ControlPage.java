package com.zangar.homeservices.control;

import java.util.List;

/** A bounded page of Control list rows: {@code total} counts every row matching the filters. */
record ControlPage<T>(long total, List<T> items) {}
