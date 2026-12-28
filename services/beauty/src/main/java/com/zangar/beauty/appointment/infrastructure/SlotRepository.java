package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.domain.SpecialistCandidate;
import com.zangar.beauty.appointment.domain.WorkingWindow;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reads behind slot availability. */
@Repository
public class SlotRepository {
    private final JdbcClient jdbc;

    SlotRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<ServiceContext> findBookableService(UUID serviceId) {
        return jdbc.sql("""
                        SELECT o.id, o.partner_id, p.name AS partner_name, o.city, p.timezone,
                               o.title_ru, o.title_kk, o.title_en, o.price_type, o.price_from_tenge, o.currency,
                               o.duration_minutes, o.buffer_minutes
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
                          AND (o.category_id IS NULL OR c.active)
                        """)
                .param("id", serviceId)
                .query((rs, i) -> new ServiceContext(
                        rs.getObject("id", UUID.class),
                        rs.getObject("partner_id", UUID.class),
                        rs.getString("partner_name"),
                        rs.getString("city"),
                        rs.getString("timezone"),
                        rs.getString("title_ru"),
                        rs.getString("title_kk"),
                        rs.getString("title_en"),
                        rs.getString("price_type"),
                        rs.getInt("price_from_tenge"),
                        rs.getString("currency").trim(),
                        rs.getInt("duration_minutes"),
                        rs.getInt("buffer_minutes")))
                .optional();
    }

    public Optional<SpecialistCandidate> findSpecialist(UUID partnerId, UUID specialistId) {
        return jdbc.sql(
                        "SELECT id, name, active, available AND NOT restricted AS available FROM specialist WHERE id = :id AND partner_id = :partner")
                .param("id", specialistId)
                .param("partner", partnerId)
                .query((rs, i) -> new SpecialistCandidate(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getBoolean("active"), rs.getBoolean("available")))
                .optional();
    }

    public Optional<WorkingWindow> window(UUID partnerId, int weekday) {
        return jdbc.sql("SELECT start_time, end_time FROM partner_schedule WHERE partner_id = :partner AND weekday = :weekday")
                .param("partner", partnerId)
                .param("weekday", weekday)
                .query((rs, i) -> new WorkingWindow(rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .optional();
    }

    /** Weekly working windows by ISO weekday of several salons. */
    public Map<UUID, Map<Integer, WorkingWindow>> weeks(List<UUID> partnerIds) {
        Map<UUID, Map<Integer, WorkingWindow>> weeks = new HashMap<>();
        jdbc.sql("SELECT partner_id, weekday, start_time, end_time FROM partner_schedule WHERE partner_id IN (:partners)")
                .param("partners", partnerIds)
                .query((rs, i) -> weeks.computeIfAbsent(rs.getObject("partner_id", UUID.class), id -> new HashMap<>())
                        .put(rs.getInt("weekday"), new WorkingWindow(
                                rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime())))
                .list();
        return weeks;
    }

    /**
     * Serialises every change of a salon's capacity until the transaction ends. "Any master" visits have no
     * master row that an exclusion constraint could protect, so check and write must not interleave.
     */
    public void lockSalon(UUID partnerId) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:key, 0))")
                .param("key", "beauty.salon." + partnerId)
                .query((rs, i) -> 0)
                .single();
    }
}
