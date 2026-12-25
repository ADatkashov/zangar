package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.TimeOffView;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class TimeOffRepository {
    private final JdbcClient jdbc;

    TimeOffRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void insert(UUID id, UUID specialistId, UUID partnerId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {
        jdbc.sql("""
                        INSERT INTO specialist_time_off (id, specialist_id, partner_id, starts_at, ends_at, reason)
                        VALUES (:id, :specialist, :partner, :starts, :ends, :reason)
                        """)
                .param("id", id)
                .param("specialist", specialistId)
                .param("partner", partnerId)
                .param("starts", startsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("ends", endsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("reason", reason)
                .update();
    }

    public List<TimeOffView> list(UUID partnerId, UUID specialistId) {
        return jdbc.sql("""
                        SELECT id, specialist_id, starts_at, ends_at, reason FROM specialist_time_off
                        WHERE specialist_id = :specialist AND partner_id = :partner
                        ORDER BY starts_at, id
                        """)
                .param("specialist", specialistId)
                .param("partner", partnerId)
                .query((rs, i) -> new TimeOffView(
                        rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class), rs.getString("reason")))
                .list();
    }

    public Optional<TimeOffView> find(UUID partnerId, UUID specialistId, UUID id) {
        return jdbc.sql("SELECT id, specialist_id, starts_at, ends_at, reason FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", id).param("specialist", specialistId).param("partner", partnerId)
                .query((rs, i) -> new TimeOffView(
                        rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class), rs.getString("reason")))
                .optional();
    }

    public int delete(UUID partnerId, UUID specialistId, UUID timeOffId) {
        return jdbc.sql("DELETE FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", timeOffId).param("specialist", specialistId).param("partner", partnerId).update();
    }
}
