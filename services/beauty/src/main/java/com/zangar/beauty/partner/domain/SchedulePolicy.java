package com.zangar.beauty.partner.domain;

import com.zangar.beauty.web.ApiException;
import java.util.HashSet;
import java.util.List;
import org.springframework.http.HttpStatus;

public final class SchedulePolicy {
    private SchedulePolicy() {}

    public static void requireValid(List<ScheduleDay> days) {
        var seen = new HashSet<Integer>();
        for (ScheduleDay day : days) {
            if (!seen.add(day.weekday()) || !day.endTime().isAfter(day.startTime())) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_schedule", "Schedule days must be unique and end after start");
            }
        }
    }
}
