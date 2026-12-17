package com.zangar.beauty.appointment;

import com.zangar.beauty.catalog.CatalogController;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.UUID;

/** Wire views for appointments. Partner/Pro views never receive the consumer subject or consumer cancel reason. */
public final class AppointmentViews {
    private AppointmentViews() {}

    public record AppointmentView(
            UUID id,
            String appointmentNumber,
            String status,
            UUID serviceId,
            String serviceTitle,
            UUID partnerId,
            String partnerName,
            String city,
            UUID specialistId,
            String specialistName,
            String priceType,
            int priceFromTenge,
            String currency,
            int durationMinutes,
            int bufferMinutes,
            OffsetDateTime slotStart,
            OffsetDateTime slotEnd,
            int version,
            OffsetDateTime createdAt,
            OffsetDateTime updatedAt,
            OffsetDateTime completionConfirmedAt,
            String consumerCancelReason) {}

    public record SlotView(OffsetDateTime start, boolean available) {}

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

    public static AppointmentView map(ResultSet rs, String language, boolean includeConsumerCancelReason) throws SQLException {
        return new AppointmentView(
                rs.getObject("id", UUID.class),
                "BK-" + rs.getLong("appointment_number"),
                rs.getString("status"),
                rs.getObject("service_id", UUID.class),
                CatalogController.localized(language, rs.getString("service_title_ru"), rs.getString("service_title_kk"), rs.getString("service_title_en")),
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
