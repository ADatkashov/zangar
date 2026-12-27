package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;

public record SlotView(OffsetDateTime start, boolean available) {}
