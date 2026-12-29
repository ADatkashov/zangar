package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import org.springframework.http.HttpStatus;

/**
 * A specialist's own week. No {@code days} means the salon's hours apply; breaks apply in both cases. It only ever
 * narrows the salon's hours.
 */
public record SpecialistWeek(List<WorkingDay> days, List<WorkingDay> breaks) {
    private static final int MAX_BREAKS = 35;

    public SpecialistWeek {
        days = List.copyOf(days);
        breaks = List.copyOf(breaks);
    }

    public void requireValid() {
        boolean badTimes = days.stream().anyMatch(SpecialistWeek::invalid) || breaks.stream().anyMatch(SpecialistWeek::invalid);
        boolean twice = days.stream().map(WorkingDay::weekday).distinct().count() != days.size();
        boolean overlapping = breaks.stream().anyMatch(a -> breaks.stream().anyMatch(b -> a != b && a.weekday() == b.weekday()
                && a.startTime().isBefore(b.endTime()) && b.startTime().isBefore(a.endTime())));
        if (badTimes || twice || overlapping || breaks.size() > MAX_BREAKS) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid working hours or breaks");
        }
    }

    private static boolean invalid(WorkingDay day) {
        return day.weekday() < DayOfWeek.MONDAY.getValue() || day.weekday() > DayOfWeek.SUNDAY.getValue()
                || day.startTime() == null || day.endTime() == null || !day.endTime().isAfter(day.startTime());
    }

    /** The time in [first, last] salon dates when the specialist does not work. */
    public List<Interval> offTimes(ZoneId zone, LocalDate first, LocalDate last) {
        List<Interval> off = new ArrayList<>();
        for (LocalDate date = first; !date.isAfter(last); date = date.plusDays(1)) {
            int weekday = date.getDayOfWeek().getValue();
            if (!days.isEmpty()) {
                var working = days.stream().filter(day -> day.weekday() == weekday).findFirst();
                if (working.isEmpty()) {
                    add(off, zone, date, LocalTime.MIN, date.plusDays(1), LocalTime.MIN);
                } else {
                    add(off, zone, date, LocalTime.MIN, date, working.get().startTime());
                    add(off, zone, date, working.get().endTime(), date.plusDays(1), LocalTime.MIN);
                }
            }
            for (WorkingDay rest : breaks) {
                if (rest.weekday() == weekday) add(off, zone, date, rest.startTime(), date, rest.endTime());
            }
        }
        return off;
    }

    private static void add(List<Interval> off, ZoneId zone, LocalDate from, LocalTime start, LocalDate to, LocalTime end) {
        var begin = from.atTime(start).atZone(zone).toInstant();
        var finish = to.atTime(end).atZone(zone).toInstant();
        if (finish.isAfter(begin)) off.add(new Interval(begin, finish));
    }
}
