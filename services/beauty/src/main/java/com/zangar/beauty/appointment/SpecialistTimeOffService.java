package com.zangar.beauty.appointment;

import com.zangar.beauty.web.ApiException;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SpecialistTimeOffService {
    private final JdbcClient jdbc;

    public SpecialistTimeOffService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record TimeOffView(UUID id, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {}

    @Transactional
    public TimeOffView createTimeOff(UUID partnerId, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {
        if (!endsAt.toInstant().isAfter(startsAt.toInstant())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_time_off", "End must be after start");
        }
        requireSpecialist(partnerId, specialistId);
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO specialist_time_off (id, specialist_id, partner_id, starts_at, ends_at, reason)
                        VALUES (:id, :specialist, :partner, :starts, :ends, :reason)
                        """)
                .param("id", id)
                .param("specialist", specialistId)
                .param("partner", partnerId)
                .param("starts", startsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("ends", endsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("reason", AppointmentService.blankToNull(reason))
                .update();
        return timeOffById(partnerId, specialistId, id);
    }

    @Transactional(readOnly = true)
    public List<TimeOffView> timeOffs(UUID partnerId, UUID specialistId) {
        requireSpecialist(partnerId, specialistId);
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

    @Transactional
    public void deleteTimeOff(UUID partnerId, UUID specialistId, UUID timeOffId) {
        int deleted = jdbc.sql("DELETE FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", timeOffId).param("specialist", specialistId).param("partner", partnerId).update();
        if (deleted == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Time off not found");
        }
    }

    private TimeOffView timeOffById(UUID partnerId, UUID specialistId, UUID id) {
        return jdbc.sql("SELECT id, specialist_id, starts_at, ends_at, reason FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", id).param("specialist", specialistId).param("partner", partnerId)
                .query((rs, i) -> new TimeOffView(
                        rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class), rs.getString("reason")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Time off not found"));
    }

    private void requireSpecialist(UUID partnerId, UUID specialistId) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND partner_id = :partner)")
                .param("id", specialistId).param("partner", partnerId).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
    }
}
