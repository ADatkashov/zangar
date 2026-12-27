package com.zangar.beauty.partner.infrastructure;

import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.partner.domain.MeView;
import com.zangar.beauty.partner.domain.SpecialistView;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class SpecialistRepository {
    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    SpecialistRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    public List<SpecialistView> listByPartner(UUID partnerId) {
        return jdbc.sql("SELECT id, partner_id, name, photo_key, active, available, verified, restricted FROM specialist WHERE partner_id = :partner ORDER BY name, id")
                .param("partner", partnerId)
                .query((rs, i) -> map(rs))
                .list();
    }

    public Optional<SpecialistView> findByPartner(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT id, partner_id, name, photo_key, active, available, verified, restricted FROM specialist WHERE id = :id AND partner_id = :partner")
                .param("id", id).param("partner", partnerId)
                .query((rs, i) -> map(rs))
                .optional();
    }

    public void insert(UUID id, UUID partnerId, String name) {
        jdbc.sql("INSERT INTO specialist (id, partner_id, name) VALUES (:id, :partner, :name)")
                .param("id", id).param("partner", partnerId).param("name", name).update();
    }

    /** Company-side availability change, scoped to the owning partner; returns rows changed. */
    public int setAvailability(UUID partnerId, UUID id, boolean available) {
        return jdbc.sql("UPDATE specialist SET available = :available, updated_at = current_timestamp WHERE id = :id AND partner_id = :partner")
                .param("available", available).param("id", id).param("partner", partnerId).update();
    }

    /** Self-service availability change; the id must come from the caller's own identity. */
    public void setOwnAvailability(UUID specialistId, boolean available) {
        jdbc.sql("UPDATE specialist SET available = :available, updated_at = current_timestamp WHERE id = :id")
                .param("available", available)
                .param("id", specialistId)
                .update();
    }

    public void setPhoto(UUID id, String key) {
        jdbc.sql("UPDATE specialist SET photo_key = :key, updated_at = current_timestamp WHERE id = :id")
                .param("key", key).param("id", id).update();
    }

    public Optional<MeView> findProfile(UUID specialistId) {
        return jdbc.sql("""
                        SELECT s.id, s.name, s.photo_key, s.partner_id, p.name AS partner_name, p.city,
                               s.active, s.available, s.verified, s.restricted
                        FROM specialist s
                        JOIN partner p ON p.id = s.partner_id
                        WHERE s.id = :id
                        """)
                .param("id", specialistId)
                .query((rs, i) -> new MeView(
                        rs.getObject("id", UUID.class), rs.getString("name"), storage.viewUrlOrNull(rs.getString("photo_key")),
                        rs.getObject("partner_id", UUID.class), rs.getString("partner_name"), rs.getString("city"),
                        rs.getBoolean("active"), rs.getBoolean("available"), rs.getBoolean("verified"), rs.getBoolean("restricted")))
                .optional();
    }

    private SpecialistView map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new SpecialistView(
                rs.getObject("id", UUID.class),
                rs.getObject("partner_id", UUID.class),
                rs.getString("name"),
                storage.viewUrlOrNull(rs.getString("photo_key")),
                rs.getBoolean("active"),
                rs.getBoolean("available"),
                rs.getBoolean("verified"),
                rs.getBoolean("restricted"));
    }
}
