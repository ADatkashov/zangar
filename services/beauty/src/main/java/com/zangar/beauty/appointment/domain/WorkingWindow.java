package com.zangar.beauty.appointment.domain;

import java.time.LocalTime;

public record WorkingWindow(LocalTime start, LocalTime end) {}
