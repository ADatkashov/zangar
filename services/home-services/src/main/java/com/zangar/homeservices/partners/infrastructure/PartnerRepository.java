package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.partners.application.PartnerDtos.ControlPartnerView;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The partner (business tenant) records. */
@Repository
public class PartnerRepository {
    private final JdbcClient jdbc;

    PartnerRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public UUID createPartner(String name, String memberSubject) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)").param("id", id).param("name", name).update();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id) VALUES (:s, :p)").param("s", memberSubject).param("p", id).update();
        return id;
    }

    public boolean partnerExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM partner WHERE id = :id").param("id", id).query(Integer.class).single() > 0;
    }

    public List<ControlPartnerView> controlPartners() {
        return jdbc.sql("""
                SELECT p.id, p.name, p.trade_name, p.city, p.phone, p.created_at,
                       (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id),
                       (SELECT count(*) FROM booking_request b WHERE b.partner_id = p.id),
                       (SELECT count(*) FROM specialist s WHERE s.partner_id = p.id)
                FROM partner p ORDER BY p.created_at DESC, p.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlPartnerView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getString(4), rs.getString(5), WireTime.iso(rs.getObject(6, OffsetDateTime.class)),
                        rs.getLong(7), rs.getLong(8), rs.getLong(9))).list();
    }
}
