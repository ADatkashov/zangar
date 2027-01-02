package com.zangar.beauty.appointment.domain;

import java.util.List;

/** {@code timeOff} are dated blocks; {@code days} empty means the salon's hours. */
public record SpecialistScheduleView(List<WorkingDay> days, List<WorkingDay> breaks, List<TimeOffView> timeOff) {}
