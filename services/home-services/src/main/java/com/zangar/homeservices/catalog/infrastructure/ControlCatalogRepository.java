package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.ControlCatalogDtos.*;
import com.zangar.homeservices.web.ControlQuery;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The offer and its attributes as Control's catalog editor reads and writes them. */
@Repository
public class ControlCatalogRepository {
    private static final String DETAIL = """
            SELECT o.id, o.partner_id, p.name, o.city, o.title, o.summary, o.title_kk, o.title_en, o.summary_kk, o.summary_en,
                   o.category_id, o.price_from, o.currency, o.price_type, o.slot_minutes, o.active, o.featured,
                   o.online_payment, o.requires_visit, o.warranty_months, o.created_at,
                   (SELECT count(*) FROM service_offer_image i WHERE i.offer_id = o.id AND i.available),
                   (SELECT count(*) FROM offer_specialist s WHERE s.offer_id = o.id AND s.active)
            FROM service_offer o JOIN partner p ON p.id = o.partner_id WHERE o.id = :id""";

    private final JdbcClient jdbc;

    ControlCatalogRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record Current(UUID partnerId, UUID categoryId, int minutes, LocalTime start, LocalTime end) {}

    /** Without attributes. */
    public Optional<ServiceDetail> detail(UUID id) {
        return jdbc.sql(DETAIL).param("id", id).query((rs, n) -> new ServiceDetail(
                rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10),
                rs.getObject(11, UUID.class), rs.getInt(12), rs.getString(13).trim(), rs.getString(14), rs.getInt(15),
                rs.getBoolean(16), rs.getBoolean(17), rs.getBoolean(18), rs.getBoolean(19), rs.getObject(20, Integer.class),
                rs.getLong(22), rs.getLong(23), rs.getObject(21, OffsetDateTime.class), List.of()))
                .optional();
    }

    public List<AttributeView> attributes(UUID id) {
        return jdbc.sql("SELECT code, value, sort_order FROM service_offer_attribute WHERE offer_id = :id AND active ORDER BY sort_order, code")
                .param("id", id).query((rs, n) -> new AttributeView(rs.getString(1), rs.getString(2), rs.getInt(3))).list();
    }

    public boolean cityActive(String city) {
        return jdbc.sql("SELECT count(*) FROM city WHERE slug = :c AND active").param("c", city).query(Long.class).single() != 0;
    }

    public boolean categoryActive(UUID id) {
        return jdbc.sql("SELECT count(*) FROM service_category WHERE id = :id AND active").param("id", id).query(Long.class).single() != 0;
    }

    /** Whether the existing offer with this id belongs to the partner; null when there is no such offer. */
    public Boolean ownedBy(UUID id, ServiceInput in) {
        return jdbc.sql("SELECT partner_id = :p FROM service_offer WHERE id = :id").param("id", id).param("p", in.partnerId())
                .query(Boolean.class).optional().orElse(null);
    }

    public int insert(UUID id, ServiceInput in) {
        return jdbc.sql("""
                    INSERT INTO service_offer(id, partner_id, city, title, summary, title_kk, title_en, summary_kk, summary_en,
                        price_from, price_type, master_name, slot_minutes, category_id, active, featured, online_payment,
                        requires_visit, warranty_months)
                    SELECT :id, p.id, :city, :title, :summary, CAST(:tkk AS text), CAST(:ten AS text), CAST(:skk AS text), CAST(:sen AS text),
                           :price, :ptype, left(p.name, 120), :slot, :cat, :active, :featured, :online, :visit,
                           CAST(:warranty AS integer)
                    FROM partner p WHERE p.id = :partner""")
                    .param("id", id).param("partner", in.partnerId()).param("city", in.city())
                    .param("title", in.title().strip()).param("summary", in.summary().strip())
                    .param("tkk", ControlQuery.blankToNull(in.titleKk())).param("ten", ControlQuery.blankToNull(in.titleEn()))
                    .param("skk", ControlQuery.blankToNull(in.summaryKk())).param("sen", ControlQuery.blankToNull(in.summaryEn()))
                    .param("price", in.priceFrom()).param("ptype", in.priceType() == null ? "from" : in.priceType())
                    .param("slot", in.durationMinutes()).param("cat", in.categoryId())
                    .param("active", in.active() == null || in.active()).param("featured", Boolean.TRUE.equals(in.featured()))
                    .param("online", in.onlinePayment() == null || in.onlinePayment())
                    .param("visit", in.requiresVisit() == null || in.requiresVisit())
                    .param("warranty", in.warrantyMonths()).update();
    }

    public Optional<Current> lock(UUID id) {
        return jdbc.sql("SELECT partner_id, category_id, slot_minutes, work_start, work_end FROM service_offer WHERE id = :id FOR UPDATE")
                .param("id", id).query((rs, n) -> new Current(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getInt(3), rs.getObject(4, LocalTime.class), rs.getObject(5, LocalTime.class)))
                .optional();
    }

    public void update(UUID id, ServiceInput in) {
        jdbc.sql("""
                UPDATE service_offer SET city = :city, title = :title, summary = :summary, title_kk = :tkk, title_en = :ten,
                    summary_kk = :skk, summary_en = :sen, price_from = :price, price_type = coalesce(:ptype, price_type),
                    slot_minutes = :slot, category_id = :cat, active = coalesce(:active, active),
                    featured = coalesce(:featured, featured), online_payment = coalesce(:online, online_payment),
                    requires_visit = coalesce(:visit, requires_visit), warranty_months = :warranty
                WHERE id = :id""")
                .param("id", id).param("city", in.city()).param("title", in.title().strip()).param("summary", in.summary().strip())
                .param("tkk", ControlQuery.blankToNull(in.titleKk())).param("ten", ControlQuery.blankToNull(in.titleEn()))
                .param("skk", ControlQuery.blankToNull(in.summaryKk())).param("sen", ControlQuery.blankToNull(in.summaryEn()))
                .param("price", in.priceFrom()).param("ptype", in.priceType()).param("slot", in.durationMinutes())
                .param("cat", in.categoryId()).param("active", in.active()).param("featured", in.featured())
                .param("online", in.onlinePayment()).param("visit", in.requiresVisit()).param("warranty", in.warrantyMonths())
                .update();
    }

    public long futureBookings(UUID id) {
        return jdbc.sql("""
                SELECT count(*) FROM booking_request WHERE offer_id = :o AND slot_start > current_timestamp
                  AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')""")
                .param("o", id).query(Long.class).single();
    }

    public boolean exists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :id").param("id", id).query(Long.class).single() != 0;
    }

    public boolean lockExists(UUID id) {
        return jdbc.sql("SELECT id FROM service_offer WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional().isPresent();
    }

    public void upsertAttribute(UUID id, AttributeInput item, int order) {
            jdbc.sql("""
                    INSERT INTO service_offer_attribute(offer_id, code, value, sort_order, active, updated_at)
                    VALUES (:id, :code, :value, :ord, true, current_timestamp)
                    ON CONFLICT (offer_id, code) DO UPDATE SET value = EXCLUDED.value, sort_order = EXCLUDED.sort_order,
                        active = true, updated_at = current_timestamp""")
                    .param("id", id).param("code", item.code()).param("value", item.value().strip()).param("ord", order).update();
    }

    public List<String> attributeCodes(UUID id) {
        return jdbc.sql("SELECT code FROM service_offer_attribute WHERE offer_id = :id AND active").param("id", id)
                .query(String.class).list();
    }

    public void hideAttribute(UUID id, String code) {
        jdbc.sql("UPDATE service_offer_attribute SET active = false, updated_at = current_timestamp WHERE offer_id = :id AND code = :c")
                        .param("id", id).param("c", code).update();
    }
}
