package com.zangar.beauty.salon.domain;

import java.time.OffsetDateTime;

/** Earliest free start within the booking window; null when the window is full. */
public record NextSlot(OffsetDateTime start) {}
