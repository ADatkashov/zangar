package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeAdminViews.*;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Special price offers as Control edits them. */
@Repository
public class HomeOfferRepository {
    private final JdbcClient jdbc;

    HomeOfferRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<OfferView> list(UUID id) {
        return jdbc.sql("""
                SELECT s.id, s.offer_id, o.title, o.city, s.percent, s.subtitle_ru, s.subtitle_kk, s.subtitle_en, s.active,
                       s.starts_at, s.ends_at, s.sort_order, s.partner_agreement, o.price_from,
                       o.price_from - round(o.price_from::numeric * s.percent / 100)::integer AS discounted, o.currency, o.price_type,
                       s.active AND o.active AND o.price_type = 'fixed' AND s.starts_at <= current_timestamp
                           AND s.ends_at > current_timestamp AS live
                FROM home_special_offer s JOIN service_offer o ON o.id = s.offer_id
                WHERE CAST(:id AS uuid) IS NULL OR s.id = :id
                ORDER BY s.active DESC, s.sort_order, s.ends_at, s.id LIMIT 200""")
                .param("id", id)
                .query((rs, i) -> new OfferView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getString(6), rs.getString(7), rs.getString(8), rs.getBoolean(9),
                        WireTime.iso(rs.getObject(10, OffsetDateTime.class)), WireTime.iso(rs.getObject(11, OffsetDateTime.class)),
                        rs.getInt(12), rs.getString(13), rs.getInt(14), rs.getInt(15), rs.getString(16).trim(), rs.getString(17),
                        rs.getBoolean(18)))
                .list();
    }

    /** The service's price type, holding its row so that two overlapping offers cannot be saved at once. */
    public Optional<String> lockPriceType(UUID service) {
        return jdbc.sql("SELECT price_type FROM service_offer WHERE id = :id FOR UPDATE").param("id", service).query(String.class).optional();
    }

    public boolean overlaps(UUID self, OfferInput in) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM home_special_offer WHERE offer_id = :o AND active AND id <> :self"
                        + " AND starts_at < :to AND ends_at > :from)")
                .param("o", in.serviceId()).param("self", self).param("from", in.startsAt()).param("to", in.endsAt())
                .query(Boolean.class).single();
    }

    public void insert(UUID id, OfferInput in, String actor) {
        bind(jdbc.sql("INSERT INTO home_special_offer (id, offer_id, percent, subtitle_ru, subtitle_kk, subtitle_en, active, starts_at,"
                + " ends_at, sort_order, partner_agreement, created_by) VALUES (:id, :o, :percent, :sru, :skk, :sen, :active, :from, :to,"
                + " :sort, :agreement, :by)"), id, in).param("by", actor).update();
    }

    public boolean update(UUID id, OfferInput in) {
        return bind(jdbc.sql("UPDATE home_special_offer SET offer_id = :o, percent = :percent, subtitle_ru = :sru, subtitle_kk = :skk,"
                + " subtitle_en = :sen, active = :active, starts_at = :from, ends_at = :to, sort_order = :sort,"
                + " partner_agreement = :agreement, updated_at = current_timestamp WHERE id = :id"), id, in).update() > 0;
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec spec, UUID id, OfferInput in) {
        return spec.param("id", id).param("o", in.serviceId()).param("percent", in.percent()).param("sru", in.subtitleRu())
                .param("skk", in.subtitleKk()).param("sen", in.subtitleEn()).param("active", in.active()).param("from", in.startsAt())
                .param("to", in.endsAt()).param("sort", in.sortOrder()).param("agreement", in.partnerAgreement());
    }
}
