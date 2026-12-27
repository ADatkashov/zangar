package com.zangar.beauty.catalog.infrastructure;

import static com.zangar.beauty.web.Inputs.blankToNull;

import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.catalog.domain.ServiceView;
import com.zangar.beauty.catalog.domain.ServiceWrite;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Owner-side service offers. Every statement is scoped to the owning partner. */
@Repository
public class ServiceOfferRepository {
    private final JdbcClient jdbc;
    private final ServiceViewRows rows;

    ServiceOfferRepository(JdbcClient jdbc, ServiceViewRows rows) {
        this.jdbc = jdbc;
        this.rows = rows;
    }

    public boolean activeCategoryExists(UUID categoryId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_category WHERE id = :id AND active)")
                .param("id", categoryId).query(Boolean.class).single();
    }

    public boolean owns(UUID partnerId, UUID serviceId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :id AND partner_id = :partner)")
                .param("id", serviceId).param("partner", partnerId).query(Boolean.class).single();
    }

    public Optional<ServiceView> findOwn(UUID partnerId, UUID serviceId) {
        return jdbc.sql("SELECT " + ServiceViewRows.SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.partner_id = :partner
                        """)
                .param("id", serviceId)
                .param("partner", partnerId)
                .query((rs, i) -> rows.map(rs, Languages.DEFAULT))
                .optional();
    }

    public List<ServiceView> listOwn(UUID partnerId) {
        return jdbc.sql("SELECT " + ServiceViewRows.SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = :partner
                        ORDER BY o.updated_at DESC, o.title_ru, o.id
                        """)
                .param("partner", partnerId)
                .query((rs, i) -> rows.map(rs, Languages.DEFAULT))
                .list();
    }

    public void insert(UUID id, UUID partnerId, String city, ServiceWrite body) {
        jdbc.sql("""
                        INSERT INTO service_offer (
                            id, partner_id, category_id, city, title_ru, title_kk, title_en,
                            description_ru, description_kk, description_en, price_type, price_from_tenge,
                            duration_minutes, buffer_minutes, active)
                        VALUES (:id, :partner, :category, :city, :titleRu, :titleKk, :titleEn,
                            :descRu, :descKk, :descEn, :priceType, :price, :duration, :buffer, :active)
                        """)
                .param("id", id)
                .param("partner", partnerId)
                .param("category", body.categoryId())
                .param("city", city)
                .param("titleRu", body.titleRu().strip())
                .param("titleKk", blankToNull(body.titleKk()))
                .param("titleEn", blankToNull(body.titleEn()))
                .param("descRu", blankToNull(body.descriptionRu()))
                .param("descKk", blankToNull(body.descriptionKk()))
                .param("descEn", blankToNull(body.descriptionEn()))
                .param("priceType", body.priceType())
                .param("price", body.priceFromTenge())
                .param("duration", body.durationMinutes())
                .param("buffer", body.bufferMinutes() == null ? 0 : body.bufferMinutes())
                .param("active", body.active())
                .update();
    }

    public int update(UUID partnerId, UUID id, ServiceWrite body) {
        int updated = jdbc.sql("""
                        UPDATE service_offer SET
                            category_id = :category, title_ru = :titleRu, title_kk = :titleKk, title_en = :titleEn,
                            description_ru = :descRu, description_kk = :descKk, description_en = :descEn,
                            price_type = :priceType, price_from_tenge = :price,
                            duration_minutes = :duration, buffer_minutes = :buffer, active = :active,
                            updated_at = current_timestamp
                        WHERE id = :id AND partner_id = :partner
                        """)
                .param("category", body.categoryId())
                .param("titleRu", body.titleRu().strip())
                .param("titleKk", blankToNull(body.titleKk()))
                .param("titleEn", blankToNull(body.titleEn()))
                .param("descRu", blankToNull(body.descriptionRu()))
                .param("descKk", blankToNull(body.descriptionKk()))
                .param("descEn", blankToNull(body.descriptionEn()))
                .param("priceType", body.priceType())
                .param("price", body.priceFromTenge())
                .param("duration", body.durationMinutes())
                .param("buffer", body.bufferMinutes() == null ? 0 : body.bufferMinutes())
                .param("active", body.active())
                .param("id", id)
                .param("partner", partnerId)
                .update();
        return updated;
    }
}
