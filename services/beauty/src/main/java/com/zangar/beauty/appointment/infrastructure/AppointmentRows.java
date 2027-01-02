package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.catalog.domain.Languages;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Projection and row mapping of appointments. */
final class AppointmentRows {
    private AppointmentRows() {}

    static final String COLUMNS = """
            a.id, a.appointment_number, a.status, a.service_id,
            a.service_title_ru, a.service_title_kk, a.service_title_en,
            a.partner_id, a.partner_name, a.city, a.specialist_id, sp.name AS specialist_name,
            a.price_type, a.price_from_tenge, a.final_price_tenge, a.final_price_status, a.agreed_price_tenge, a.currency, a.duration_minutes, a.buffer_minutes,
            a.slot_start, a.slot_end, a.version, a.created_at, a.updated_at, cc.confirmed_at AS completion_confirmed_at,
            a.consumer_cancel_reason, pt.address_text, pt.latitude, pt.longitude,
            pay.status AS payment_status, pay.method AS payment_method,
            a.client_name, a.client_phone_masked, a.client_contact_source, a.source,
            promo.code AS promo_code, coalesce(used.discount_tenge, 0) AS discount_tenge,
            EXISTS (SELECT 1 FROM review r WHERE r.appointment_id = a.id) AS reviewed,
            (SELECT max(e.created_at) FROM appointment_event e WHERE e.appointment_id = a.id
               AND e.from_status = 'pending' AND e.to_status IN ('confirmed', 'assigned')) AS confirmed_at,
            (SELECT max(e.created_at) FROM appointment_event e WHERE e.appointment_id = a.id
               AND e.to_status = 'assigned' AND e.from_status <> 'assigned') AS assigned_at
            """;

    static final String FROM = """
            FROM appointment_request a
            JOIN partner pt ON pt.id = a.partner_id
            LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id
            LEFT JOIN specialist sp ON sp.id = a.specialist_id
            LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id
            LEFT JOIN beauty_promo_redemption used
                ON used.appointment_id = a.id AND used.status IN ('reserved', 'redeemed')
            LEFT JOIN beauty_promo_code promo ON promo.id = used.promo_id
            """;

    static AppointmentView map(ResultSet rs, String language, boolean includeConsumerCancelReason) throws SQLException {
        return map(rs, language, includeConsumerCancelReason, false);
    }

    /** {@code includeContact} is for the salon side; a refused or cancelled visit needs no contact any more. */
    static AppointmentView map(ResultSet rs, String language, boolean includeConsumerCancelReason,
                               boolean includeContact) throws SQLException {
        boolean contact = includeContact && !List.of("cancelled", "declined").contains(rs.getString("status"));
        return new AppointmentView(
                rs.getObject("id", UUID.class),
                "BK-" + rs.getLong("appointment_number"),
                rs.getString("status"),
                rs.getObject("service_id", UUID.class),
                Languages.localized(language, rs.getString("service_title_ru"), rs.getString("service_title_kk"), rs.getString("service_title_en")),
                rs.getObject("partner_id", UUID.class),
                rs.getString("partner_name"),
                rs.getString("city"),
                rs.getObject("specialist_id", UUID.class),
                rs.getString("specialist_name"),
                rs.getString("price_type"),
                rs.getInt("price_from_tenge"),
                rs.getString("currency").trim(),
                rs.getInt("duration_minutes"),
                rs.getInt("buffer_minutes"),
                rs.getObject("slot_start", OffsetDateTime.class),
                rs.getObject("slot_end", OffsetDateTime.class),
                rs.getInt("version"),
                rs.getObject("created_at", OffsetDateTime.class),
                rs.getObject("updated_at", OffsetDateTime.class),
                rs.getObject("completion_confirmed_at", OffsetDateTime.class),
                includeConsumerCancelReason ? rs.getString("consumer_cancel_reason") : null,
                rs.getString("address_text"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                rs.getString("payment_status") == null ? "not_selected" : rs.getString("payment_status"),
                rs.getString("payment_method"),
                rs.getBoolean("reviewed"),
                List.of(),
                contact ? rs.getString("client_name") : null,
                contact ? rs.getString("client_phone_masked") : null,
                contact ? rs.getString("client_contact_source") : null,
                rs.getString("source"),
                rs.getString("promo_code"),
                rs.getInt("discount_tenge"),
                (rs.getObject("agreed_price_tenge") != null
                        ? rs.getInt("agreed_price_tenge") : rs.getInt("price_from_tenge")) - rs.getInt("discount_tenge"),
                rs.getObject("final_price_tenge", Integer.class),
                rs.getString("final_price_status"),
                rs.getObject("agreed_price_tenge", Integer.class),
                rs.getObject("confirmed_at", OffsetDateTime.class),
                rs.getObject("assigned_at", OffsetDateTime.class));
    }
}
