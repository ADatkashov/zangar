package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.catalog.domain.Languages;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.UUID;

/** Projection and row mapping of appointments. */
final class AppointmentRows {
    private AppointmentRows() {}

    static final String COLUMNS = """
            a.id, a.appointment_number, a.status, a.service_id,
            a.service_title_ru, a.service_title_kk, a.service_title_en,
            a.partner_id, a.partner_name, a.city, a.specialist_id, sp.name AS specialist_name,
            a.price_type, a.price_from_tenge, a.currency, a.duration_minutes, a.buffer_minutes,
            a.slot_start, a.slot_end, a.version, a.created_at, a.updated_at, cc.confirmed_at AS completion_confirmed_at,
            a.consumer_cancel_reason
            """;

    static final String FROM = """
            FROM appointment_request a
            LEFT JOIN specialist sp ON sp.id = a.specialist_id
            LEFT JOIN completion_confirmation cc ON cc.appointment_id = a.id
            """;

    static AppointmentView map(ResultSet rs, String language, boolean includeConsumerCancelReason) throws SQLException {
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
                includeConsumerCancelReason ? rs.getString("consumer_cancel_reason") : null);
    }
}
