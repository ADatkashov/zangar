package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.SpecialistWeek;
import com.zangar.beauty.appointment.domain.WorkingDay;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Time;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class SpecialistScheduleRepository {
    private final JdbcClient jdbc;

    SpecialistScheduleRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Own hours and breaks of one specialist, with the salon's time zone. */
    public record Week(UUID partnerId, UUID specialistId, ZoneId zone, SpecialistWeek hours) {}

    private static final class Rows {
        private UUID partner;
        private ZoneId zone;
        private final List<WorkingDay> days = new ArrayList<>();
        private final List<WorkingDay> breaks = new ArrayList<>();
    }

    /** Specialists of these salons that have hours or breaks of their own. */
    public List<Week> weeks(Collection<UUID> partnerIds) {
        if (partnerIds.isEmpty()) return List.of();
        Map<UUID, Rows> rows = new LinkedHashMap<>();
        jdbc.sql("""
                        SELECT w.partner_id, w.specialist_id, w.weekday, w.start_time, w.end_time, w.pause, p.timezone
                        FROM (SELECT partner_id, specialist_id, weekday, start_time, end_time, false AS pause
                              FROM specialist_schedule WHERE partner_id IN (:partners)
                              UNION ALL
                              SELECT partner_id, specialist_id, weekday, start_time, end_time, true
                              FROM specialist_break WHERE partner_id IN (:partners)) w
                        JOIN partner p ON p.id = w.partner_id
                        ORDER BY w.specialist_id, w.weekday, w.start_time
                        """)
                .param("partners", partnerIds)
                .query((rs, i) -> {
                    Rows row = rows.computeIfAbsent(rs.getObject("specialist_id", UUID.class), id -> new Rows());
                    row.partner = rs.getObject("partner_id", UUID.class);
                    row.zone = ZoneId.of(rs.getString("timezone"));
                    return (rs.getBoolean("pause") ? row.breaks : row.days).add(day(rs));
                })
                .list();
        return rows.entrySet().stream()
                .map(e -> new Week(e.getValue().partner, e.getKey(), e.getValue().zone,
                        new SpecialistWeek(e.getValue().days, e.getValue().breaks)))
                .toList();
    }

    public void replace(UUID partnerId, UUID specialistId, SpecialistWeek week) {
        for (String table : List.of("specialist_schedule", "specialist_break")) {
            jdbc.sql("DELETE FROM " + table + " WHERE partner_id = :partner AND specialist_id = :specialist")
                    .param("partner", partnerId).param("specialist", specialistId).update();
        }
        week.days().forEach(day -> insert("specialist_schedule", partnerId, specialistId, day));
        week.breaks().forEach(day -> insert("specialist_break", partnerId, specialistId, day));
    }

    private void insert(String table, UUID partnerId, UUID specialistId, WorkingDay day) {
        jdbc.sql("INSERT INTO " + table + " (specialist_id, partner_id, weekday, start_time, end_time) "
                        + "VALUES (:specialist, :partner, :weekday, :start, :end)")
                .param("specialist", specialistId).param("partner", partnerId).param("weekday", day.weekday())
                .param("start", Time.valueOf(day.startTime())).param("end", Time.valueOf(day.endTime()))
                .update();
    }

    private static WorkingDay day(ResultSet rs) throws SQLException {
        return new WorkingDay(rs.getInt("weekday"), rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime());
    }
}
