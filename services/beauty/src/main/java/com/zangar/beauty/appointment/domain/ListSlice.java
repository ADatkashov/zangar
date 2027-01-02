package com.zangar.beauty.appointment.domain;

import java.util.List;

/** A page of a list and whether another one follows. */
public record ListSlice<T>(List<T> items, boolean hasNext) {}
