package com.zangar.beauty.catalog.infrastructure;

import static com.zangar.beauty.catalog.domain.Languages.localized;

import com.zangar.beauty.catalog.domain.ServiceView;
import com.zangar.beauty.media.domain.PhotoStorage;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** The one projection and row mapping of a service offer, shared by public and owner reads. */
@Component
class ServiceViewRows {
    static final String SERVICE_COLUMNS = """
            o.id, o.partner_id, p.name AS partner_name, o.city, p.address_text, p.latitude, p.longitude,
            o.category_id, c.code AS category_code,
            o.title_ru, o.title_kk, o.title_en, o.description_ru, o.description_kk, o.description_en,
            o.price_type, o.price_from_tenge, o.currency, o.duration_minutes, o.buffer_minutes, o.active,
            o.suspended_at IS NOT NULL AS suspended,
            (SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
             ORDER BY g.sort_order, g.id LIMIT 1) AS image_key
            """;

    private final PhotoStorage storage;

    ServiceViewRows(PhotoStorage storage) {
        this.storage = storage;
    }

    ServiceView map(ResultSet rs, String language) throws SQLException {
        return new ServiceView(
                rs.getObject("id", UUID.class),
                rs.getObject("partner_id", UUID.class),
                rs.getString("partner_name"),
                rs.getString("city"),
                rs.getString("address_text"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                storage.viewUrlOrNull(rs.getString("image_key")),
                rs.getObject("category_id", UUID.class),
                rs.getString("category_code"),
                localized(language, rs.getString("title_ru"), rs.getString("title_kk"), rs.getString("title_en")),
                localized(language, rs.getString("description_ru"), rs.getString("description_kk"), rs.getString("description_en")),
                rs.getString("price_type"),
                rs.getInt("price_from_tenge"),
                rs.getString("currency").trim(),
                rs.getInt("duration_minutes"),
                rs.getInt("buffer_minutes"),
                rs.getBoolean("active"),
                rs.getBoolean("suspended"));
    }
}
