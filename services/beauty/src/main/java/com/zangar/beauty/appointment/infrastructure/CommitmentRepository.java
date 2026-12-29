package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.UpcomingVisit;
import com.zangar.beauty.appointment.domain.Interval;
import java.time.OffsetDateTime;
import com.zangar.beauty.appointment.domain.WorkingDay;
import java.sql.Time;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Live visits already promised to one specialist. */
@Repository
public class CommitmentRepository {
    private final JdbcClient jdbc;

    CommitmentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** A live visit of the specialist overlaps [from, to). */
    public boolean hasLiveVisit(UUID partnerId, UUID specialistId, Instant from, Instant to) {
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM appointment_request
                        WHERE partner_id = :partner AND specialist_id = :specialist
                          AND status IN ('pending','confirmed','assigned','accepted','in_progress')
                          AND slot_start < :to AND :from < slot_end)
                        """)
                .param("partner", partnerId)
                .param("specialist", specialistId)
                .param("from", from.atOffset(ZoneOffset.UTC))
                .param("to", to.atOffset(ZoneOffset.UTC))
                .query(Boolean.class)
                .single();
    }

    private static final int MAX_LISTED = 10;

    /** Live bookings of the salon that have not started yet, soonest first. */
    public List<UpcomingVisit> upcoming(UUID partnerId, Instant now) {
        return jdbc.sql("""
                        SELECT appointment_number, specialist_id, slot_start, slot_end FROM appointment_request
                        WHERE partner_id = :partner AND slot_start > :now
                          AND status IN ('pending','confirmed','assigned','accepted','in_progress')
                        ORDER BY slot_start, id
                        """)
                .param("partner", partnerId)
                .param("now", now.atOffset(ZoneOffset.UTC))
                .query((rs, i) -> new UpcomingVisit("BK-" + rs.getLong("appointment_number"),
                        rs.getObject("specialist_id", UUID.class),
                        new Interval(rs.getObject("slot_start", OffsetDateTime.class).toInstant(),
                                rs.getObject("slot_end", OffsetDateTime.class).toInstant())))
                .list();
    }

    /**
     * Numbers of upcoming live bookings that fit today's weekly hours but would not fit {@code days}, soonest first.
     */
    public List<String> strandedBySchedule(UUID partnerId, Instant now, List<WorkingDay> days) {
        Map<Integer, WorkingDay> next = days.stream().collect(Collectors.toMap(WorkingDay::weekday, Function.identity()));
        record Visit(String number, int weekday, LocalDateTime start, LocalDateTime end, Time open, Time close) {}
        return jdbc.sql("""
                        SELECT a.appointment_number, a.slot_start AT TIME ZONE p.timezone AS local_start,
                               a.slot_end AT TIME ZONE p.timezone AS local_end, s.start_time, s.end_time
                        FROM appointment_request a
                        JOIN partner p ON p.id = a.partner_id
                        JOIN partner_schedule s ON s.partner_id = a.partner_id
                             AND s.weekday = extract(isodow FROM a.slot_start AT TIME ZONE p.timezone)
                        WHERE a.partner_id = :partner AND a.slot_start > :now
                          AND a.status IN ('pending','confirmed','assigned','accepted','in_progress')
                        ORDER BY a.slot_start
                        """)
                .param("partner", partnerId)
                .param("now", now.atOffset(ZoneOffset.UTC))
                .query((rs, i) -> {
                    LocalDateTime start = rs.getObject("local_start", LocalDateTime.class);
                    return new Visit("BK-" + rs.getLong("appointment_number"), start.getDayOfWeek().getValue(), start,
                            rs.getObject("local_end", LocalDateTime.class), rs.getTime("start_time"), rs.getTime("end_time"));
                })
                .list().stream()
                .filter(v -> fits(v.start(), v.end(), v.open().toLocalTime(), v.close().toLocalTime()))
                .filter(v -> {
                    WorkingDay day = next.get(v.weekday());
                    return day == null || !fits(v.start(), v.end(), day.startTime(), day.endTime());
                })
                .map(Visit::number)
                .limit(MAX_LISTED)
                .toList();
    }

    private static boolean fits(LocalDateTime start, LocalDateTime end, LocalTime open, LocalTime close) {
        return start.toLocalDate().equals(end.toLocalDate())
                && !start.toLocalTime().isBefore(open) && !end.toLocalTime().isAfter(close);
    }
}
