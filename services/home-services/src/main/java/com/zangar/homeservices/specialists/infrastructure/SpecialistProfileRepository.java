package com.zangar.homeservices.specialists.infrastructure;

import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.Document;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.Profile;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ProfileInput;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** One specialist's file as Control reads and edits it. */
@Repository
public class SpecialistProfileRepository {
    private final JdbcClient jdbc;

    SpecialistProfileRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The profile with statistics and an empty document list. */
    public Optional<Profile> profile(UUID id) {
        return jdbc.sql("""
                SELECT s.id, s.name, s.phone, s.specialty_ru, s.specialty_kk, s.specialty_en, s.experience_years, p.id, p.name,
                       (SELECT min(o.city) FROM service_offer o WHERE o.partner_id = s.partner_id),
                       s.active, s.verified, s.restricted, s.available, s.created_at,
                       st.last_at, st.orders, st.completed, st.cancelled, rt.avg, rt.cnt
                FROM specialist s JOIN partner p ON p.id = s.partner_id
                CROSS JOIN LATERAL (SELECT max(coalesce(b.completed_at, b.started_at, b.created_at)) AS last_at, count(*) AS orders,
                        count(*) FILTER (WHERE b.status = 'completed') AS completed,
                        count(*) FILTER (WHERE b.status = 'cancelled') AS cancelled
                    FROM booking_request b WHERE b.specialist_id = s.id) st
                CROSS JOIN LATERAL (SELECT round(avg(r.rating), 2) AS avg, count(*) AS cnt FROM review r
                    JOIN booking_request b ON b.id = r.booking_id
                    WHERE b.specialist_id = s.id AND r.published AND b.status = 'completed') rt
                WHERE s.id = :id""").param("id", id).query((rs, n) -> {
                    long completed = rs.getLong(18);
                    long cancelled = rs.getLong(19);
                    Integer success = completed + cancelled == 0 ? null : (int) Math.round(100.0 * completed / (completed + cancelled));
                    return new Profile(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                            rs.getString(6), rs.getObject(7, Integer.class), rs.getObject(8, UUID.class), rs.getString(9), rs.getString(10),
                            rs.getBoolean(11), rs.getBoolean(12), rs.getBoolean(13), rs.getBoolean(14),
                            rs.getObject(15, OffsetDateTime.class), rs.getObject(16, OffsetDateTime.class), rs.getLong(17), completed,
                            cancelled, success, rs.getBigDecimal(20), rs.getLong(21), java.util.List.of());
                }).optional();
    }

    public List<Document> documents(UUID id) {
        return jdbc.sql("SELECT id, kind, status, created_at, decided_at FROM specialist_document WHERE specialist_id = :id ORDER BY created_at, id LIMIT 50")
                .param("id", id).query((rs, n) -> new Document(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class), rs.getObject(5, OffsetDateTime.class))).list();
    }

    public int update(UUID id, ProfileInput in) {
        return jdbc.sql("""
                UPDATE specialist SET name = :name, specialty_ru = nullif(btrim(CAST(:ru AS text)), ''),
                    specialty_kk = nullif(btrim(CAST(:kk AS text)), ''), specialty_en = nullif(btrim(CAST(:en AS text)), ''),
                    experience_years = :exp WHERE id = :id""")
                .param("id", id).param("name", in.name().strip()).param("ru", in.specialtyRu()).param("kk", in.specialtyKk())
                .param("en", in.specialtyEn()).param("exp", in.experienceYears()).update();
    }

    public Optional<Boolean> lockActive(UUID id) {
        return jdbc.sql("SELECT active FROM specialist WHERE id = :id FOR UPDATE").param("id", id).query(Boolean.class)
                .optional();
    }

    public boolean hasLiveJobs(UUID id) {
        return jdbc.sql("""
                    SELECT count(*) FROM booking_request WHERE specialist_id = :id
                      AND status IN ('assigned','accepted','en_route','arrived','in_progress')""")
                    .param("id", id).query(Long.class).single() > 0;
    }

    public void setActive(UUID id, boolean active) {
        jdbc.sql("UPDATE specialist SET active = :a WHERE id = :id").param("a", active).param("id", id).update();
    }
}
