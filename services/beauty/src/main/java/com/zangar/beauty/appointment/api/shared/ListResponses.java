package com.zangar.beauty.appointment.api.shared;

import com.zangar.beauty.appointment.domain.ListSlice;
import java.util.List;
import org.springframework.http.ResponseEntity;

/** The list body stays a plain array; whether another page exists travels in a header. */
public final class ListResponses {
    public static final String HAS_NEXT = "X-Has-Next";

    private ListResponses() {}

    public static <T> ResponseEntity<List<T>> of(ListSlice<T> slice) {
        return ResponseEntity.ok().header(HAS_NEXT, Boolean.toString(slice.hasNext())).body(slice.items());
    }
}
