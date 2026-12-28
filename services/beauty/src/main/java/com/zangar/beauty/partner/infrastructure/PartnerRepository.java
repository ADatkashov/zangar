package com.zangar.beauty.partner.infrastructure;

import static com.zangar.beauty.web.Inputs.blankToNull;

import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.partner.domain.PartnerView;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class PartnerRepository {
    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    PartnerRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    public Optional<PartnerView> find(UUID id) {
        return jdbc.sql("""
                        SELECT id, name, city, address_text, latitude, longitude, logo_key, timezone, active
                        FROM partner WHERE id = :id
                        """)
                .param("id", id)
                .query((rs, i) -> new PartnerView(
                        rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("city"),
                        rs.getString("address_text"), rs.getBigDecimal("latitude"), rs.getBigDecimal("longitude"),
                        storage.viewUrlOrNull(rs.getString("logo_key")),
                        rs.getString("timezone"), rs.getBoolean("active")))
                .optional();
    }

    public List<UUID> idsByName() {
        return jdbc.sql("SELECT id FROM partner ORDER BY name, id")
                .query(UUID.class)
                .list();
    }

    public boolean memberExists(String subject) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM partner_member WHERE subject = :subject)")
                .param("subject", subject)
                .query(Boolean.class)
                .single();
    }

    public void insert(UUID id, String name, String city, String addressText, BigDecimal latitude, BigDecimal longitude, String timezone) {
        jdbc.sql("""
                        INSERT INTO partner (id, name, city, address_text, latitude, longitude, timezone)
                        VALUES (:id, :name, :city, :address, :latitude, :longitude, :timezone)
                        """)
                .param("id", id)
                .param("name", name)
                .param("city", city)
                .param("address", blankToNull(addressText))
                .param("latitude", latitude)
                .param("longitude", longitude)
                .param("timezone", timezone)
                .update();
    }

    public void updateProfile(UUID id, String name, String addressText, BigDecimal latitude, BigDecimal longitude) {
        jdbc.sql("""
                        UPDATE partner SET name = :name, address_text = :address, latitude = :latitude,
                            longitude = :longitude, updated_at = current_timestamp
                        WHERE id = :id
                        """)
                .param("name", name)
                .param("address", blankToNull(addressText))
                .param("latitude", latitude)
                .param("longitude", longitude)
                .param("id", id)
                .update();
    }

    public void addMember(String subject, UUID partnerId) {
        jdbc.sql("INSERT INTO partner_member (subject, partner_id) VALUES (:subject, :partner)")
                .param("subject", subject)
                .param("partner", partnerId)
                .update();
    }

    public void setLogo(UUID partnerId, String key) {
        jdbc.sql("UPDATE partner SET logo_key = :key, updated_at = current_timestamp WHERE id = :id")
                .param("key", key).param("id", partnerId).update();
    }
}
