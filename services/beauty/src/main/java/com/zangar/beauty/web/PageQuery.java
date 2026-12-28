package com.zangar.beauty.web;

import java.util.List;
import org.springframework.http.HttpStatus;

/** A checked zero-based page request of a Control list. */
public record PageQuery(int page, int size) {
    private static final int MAX_SIZE = 100;

    public PageQuery {
        if (page < 0 || size < 1 || size > MAX_SIZE) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "page >= 0 and size 1..100 are required");
        }
    }

    public long offset() { return (long) page * size; }

    public <T> PageResult<T> result(long total, List<T> items) {
        return new PageResult<>(total, items, offset() + items.size() < total);
    }
}
