package com.zangar.beauty.partner.application;

import com.zangar.beauty.partner.domain.ScheduleDay;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;

public record ScheduleWrite(@NotNull @Size(max = 7) List<@NotNull @Valid ScheduleDay> days) {}
