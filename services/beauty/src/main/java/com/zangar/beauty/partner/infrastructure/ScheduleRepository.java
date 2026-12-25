package com.zangar.beauty.partner.infrastructure;

import com.zangar.beauty.partner.domain.ScheduleDay;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class ScheduleRepository {
    private final JdbcClient jdbc;

    ScheduleRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<ScheduleDay> list(UUID partnerId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :partner ORDER BY weekday")
                .param("partner", partnerId)
                .query((rs, i) -> new ScheduleDay(rs.getInt("weekday"), rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .list();
    }

    public void replace(UUID partnerId, List<ScheduleDay> days) {
        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = :partner").param("partner", partnerId).update();
        for (ScheduleDay day : days) {
            jdbc.sql("INSERT INTO partner_schedule (partner_id, weekday, start_time, end_time) VALUES (:partner, :weekday, :start, :end)")
                    .param("partner", partnerId)
                    .param("weekday", day.weekday())
                    .param("start", day.startTime())
                    .param("end", day.endTime())
                    .update();
        }
    }
}
