package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeRows.*;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Masters of a city. A master works there when their company sells a bookable service there. */
@Repository
public class HomeMasterRepository {
    private final JdbcClient jdbc;

    HomeMasterRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static String select(String l) {
        String specialty = l.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + l + ", s.specialty_ru)";
        return "SELECT s.id, s.name, s.photo_key, " + specialty + " AS specialty, s.verified, s.experience_years, p.name AS partner_name,"
                + " s.partner_id, rt.rating, coalesce(rt.n, 0) AS reviews FROM specialist s JOIN partner p ON p.id = s.partner_id"
                + " LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                + " JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                + " WHERE b.specialist_id = s.id AND b.status = 'completed') rt ON true"
                + " WHERE s.active AND NOT s.restricted AND EXISTS (SELECT 1" + HomeSql.FROM + " WHERE o.partner_id = s.partner_id AND"
                + HomeSql.VISIBLE + ")";
    }

    private static MasterRow row(java.sql.ResultSet rs, int i) throws java.sql.SQLException {
        return new MasterRow(rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("photo_key"), rs.getString("specialty"),
                rs.getBoolean("verified"), rs.getBigDecimal("rating"), rs.getLong("reviews"), (Integer) rs.getObject("experience_years"),
                rs.getString("partner_name"), rs.getObject("partner_id", UUID.class));
    }

    public List<MasterRow> masters(String city, String l, int limit) {
        return jdbc.sql(select(l) + " ORDER BY rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, s.verified DESC, s.name, s.id LIMIT :n")
                .param("c", city).param("n", limit).query(HomeMasterRepository::row).list();
    }

    /** The customer's own marked masters who work in the city. */
    public List<MasterRow> marked(Set<UUID> ids, String city, String l, int limit) {
        if (ids.isEmpty()) return List.of();
        return jdbc.sql(select(l) + " AND s.id IN (:ids) ORDER BY rt.rating DESC NULLS LAST, s.name, s.id LIMIT :n")
                .param("c", city).param("ids", ids).param("n", limit).query(HomeMasterRepository::row).list();
    }

    public Optional<MasterRow> master(UUID id, String city, String l) {
        return jdbc.sql(select(l) + " AND s.id = :id").param("c", city).param("id", id).query(HomeMasterRepository::row).optional();
    }

    /** The services the master is assigned to; when the company has not assigned any, the company's services in the city. */
    public List<CardRow> services(UUID master, UUID partner, String city, String l) {
        return jdbc.sql("SELECT " + HomeSql.columns(l) + HomeSql.FROM + " WHERE " + HomeSql.VISIBLE + " AND o.partner_id = :p"
                + " AND (EXISTS (SELECT 1 FROM offer_specialist os WHERE os.offer_id = o.id AND os.specialist_id = :m AND os.active)"
                + " OR NOT EXISTS (SELECT 1 FROM offer_specialist os WHERE os.specialist_id = :m AND os.active))"
                + " ORDER BY o.created_at, o.id LIMIT 50")
                .param("c", city).param("p", partner).param("m", master).query(HomeSql::card).list();
    }
}
