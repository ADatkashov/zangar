package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.application.ControlCatalogDtos.AttributeInput;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.AttributeView;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.ServiceDetail;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.ServiceInput;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.time.Duration;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control's catalog editor: create and edit a service on behalf of a partner, and its attributes. Every mutation is audited. */
@Service
public class ControlCatalogService {
    private static final String DETAIL = """
            SELECT o.id, o.partner_id, p.name, o.city, o.title, o.summary, o.title_kk, o.title_en, o.summary_kk, o.summary_en,
                   o.category_id, o.price_from, o.currency, o.price_type, o.slot_minutes, o.active, o.featured,
                   o.online_payment, o.requires_visit, o.warranty_months, o.created_at,
                   (SELECT count(*) FROM service_offer_image i WHERE i.offer_id = o.id AND i.available),
                   (SELECT count(*) FROM offer_specialist s WHERE s.offer_id = o.id AND s.active)
            FROM service_offer o JOIN partner p ON p.id = o.partner_id WHERE o.id = :id""";

    private record Current(UUID partnerId, UUID categoryId, int minutes, LocalTime start, LocalTime end) {}

    private final JdbcClient jdbc;

    public ControlCatalogService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    @Transactional(readOnly = true)
    public ServiceDetail detail(UUID id) {
        ServiceDetail row = jdbc.sql(DETAIL).param("id", id).query((rs, n) -> new ServiceDetail(
                rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10),
                rs.getObject(11, UUID.class), rs.getInt(12), rs.getString(13).trim(), rs.getString(14), rs.getInt(15),
                rs.getBoolean(16), rs.getBoolean(17), rs.getBoolean(18), rs.getBoolean(19), rs.getObject(20, Integer.class),
                rs.getLong(22), rs.getLong(23), rs.getObject(21, OffsetDateTime.class), List.of()))
                .optional().orElseThrow(ControlCatalogService::notFound);
        return new ServiceDetail(row.id(), row.partnerId(), row.partnerName(), row.city(), row.title(), row.summary(),
                row.titleKk(), row.titleEn(), row.summaryKk(), row.summaryEn(), row.categoryId(), row.priceFrom(),
                row.currency(), row.priceType(), row.durationMinutes(), row.active(), row.featured(), row.onlinePayment(),
                row.requiresVisit(), row.warrantyMonths(), row.imageCount(), row.specialistCount(), row.createdAt(),
                attributes(id));
    }

    private List<AttributeView> attributes(UUID id) {
        return jdbc.sql("SELECT code, value, sort_order FROM service_offer_attribute WHERE offer_id = :id AND active ORDER BY sort_order, code")
                .param("id", id).query((rs, n) -> new AttributeView(rs.getString(1), rs.getString(2), rs.getInt(3))).list();
    }

    private void requireCity(String city) {
        if (jdbc.sql("SELECT count(*) FROM city WHERE slug = :c AND active").param("c", city).query(Long.class).single() == 0) {
            throw unprocessable("invalid_city", "Unknown or inactive city");
        }
    }

    private void requireCategory(UUID id) {
        if (jdbc.sql("SELECT count(*) FROM service_category WHERE id = :id AND active").param("id", id).query(Long.class).single() == 0) {
            throw unprocessable("invalid_category", "Unknown or inactive category");
        }
    }

    @Transactional
    public ServiceDetail create(Jwt actor, ServiceInput in) {
        if (in.partnerId() == null) {
            throw unprocessable("partner_required", "A service belongs to a partner");
        }
        UUID id = in.id() == null ? UUID.randomUUID() : in.id();
        Boolean owner = jdbc.sql("SELECT partner_id = :p FROM service_offer WHERE id = :id").param("id", id).param("p", in.partnerId())
                .query(Boolean.class).optional().orElse(null);
        if (owner != null) {
            if (!owner) {
                throw new ApiException(HttpStatus.CONFLICT, "id_in_use", "This service id belongs to another partner");
            }
            return detail(id);
        }
        requireCity(in.city());
        requireCategory(in.categoryId());
        int inserted;
        try {
            inserted = jdbc.sql("""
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
        } catch (DuplicateKeyException race) {
            return detail(id);
        }
        if (inserted == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found");
        }
        ControlAudit.record(jdbc, actor, "service.create", id);
        return detail(id);
    }

    @Transactional
    public ServiceDetail update(Jwt actor, UUID id, ServiceInput in) {
        Current current = jdbc.sql("SELECT partner_id, category_id, slot_minutes, work_start, work_end FROM service_offer WHERE id = :id FOR UPDATE")
                .param("id", id).query((rs, n) -> new Current(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getInt(3), rs.getObject(4, LocalTime.class), rs.getObject(5, LocalTime.class)))
                .optional().orElseThrow(ControlCatalogService::notFound);
        if (in.partnerId() != null && !in.partnerId().equals(current.partnerId())) {
            throw unprocessable("partner_immutable", "A service cannot move to another partner");
        }
        requireCity(in.city());
        if (!in.categoryId().equals(current.categoryId())) {
            requireCategory(in.categoryId());
        }
        checkDuration(id, in.durationMinutes(), current);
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
        ControlAudit.record(jdbc, actor, "service.update", id);
        return detail(id);
    }

    /** The slot grid must not move under future requests, and at least one slot must fit the working day. */
    private void checkDuration(UUID id, int minutes, Current current) {
        if (Duration.between(current.start(), current.end()).toMinutes() < minutes) {
            throw unprocessable("invalid_hours", "The duration must fit the service working hours");
        }
        if (minutes != current.minutes() && jdbc.sql("""
                SELECT count(*) FROM booking_request WHERE offer_id = :o AND slot_start > current_timestamp
                  AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')""")
                .param("o", id).query(Long.class).single() > 0) {
            throw new ApiException(HttpStatus.CONFLICT, "schedule_locked", "Duration cannot change while future requests hold slots");
        }
    }

    @Transactional(readOnly = true)
    public List<AttributeView> getAttributes(UUID id) {
        if (jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :id").param("id", id).query(Long.class).single() == 0) {
            throw notFound();
        }
        return attributes(id);
    }

    /** Replaces the active attribute set: listed codes are upserted in order, other active codes are hidden (never deleted). */
    @Transactional
    public List<AttributeView> replaceAttributes(Jwt actor, UUID id, List<AttributeInput> items) {
        if (jdbc.sql("SELECT id FROM service_offer WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional().isEmpty()) {
            throw notFound();
        }
        Set<String> codes = new HashSet<>();
        int order = 0;
        for (AttributeInput item : items) {
            if (!codes.add(item.code())) {
                throw unprocessable("duplicate_attribute", "An attribute code can appear once");
            }
            jdbc.sql("""
                    INSERT INTO service_offer_attribute(offer_id, code, value, sort_order, active, updated_at)
                    VALUES (:id, :code, :value, :ord, true, current_timestamp)
                    ON CONFLICT (offer_id, code) DO UPDATE SET value = EXCLUDED.value, sort_order = EXCLUDED.sort_order,
                        active = true, updated_at = current_timestamp""")
                    .param("id", id).param("code", item.code()).param("value", item.value().strip()).param("ord", order++).update();
        }
        for (String code : jdbc.sql("SELECT code FROM service_offer_attribute WHERE offer_id = :id AND active").param("id", id)
                .query(String.class).list()) {
            if (!codes.contains(code)) {
                jdbc.sql("UPDATE service_offer_attribute SET active = false, updated_at = current_timestamp WHERE offer_id = :id AND code = :c")
                        .param("id", id).param("c", code).update();
            }
        }
        ControlAudit.record(jdbc, actor, "service.attributes", id);
        return attributes(id);
    }
}
