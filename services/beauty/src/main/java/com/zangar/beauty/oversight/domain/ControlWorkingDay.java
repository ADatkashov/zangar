package com.zangar.beauty.oversight.domain;

import java.time.LocalTime;

public record ControlWorkingDay(int weekday, LocalTime startTime, LocalTime endTime) {}
