package com.zangar.beauty.appointment;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.UUID;

/** Review wire shape. It deliberately has no consumer subject in any role view. */
public final class ReviewViews {
    private ReviewViews() {}

    public record ReviewView(
            UUID id,
            UUID appointmentId,
            String appointmentNumber,
            String serviceTitle,
            UUID partnerId,
            String partnerName,
            UUID specialistId,
            String specialistName,
            int rating,
            Boolean punctual,
            Boolean quality,
            Boolean tidy,
            String comment,
            boolean published,
            OffsetDateTime createdAt,
            OffsetDateTime publishedAt) {}

    static final String COLUMNS = """
            r.id, r.appointment_id, a.appointment_number,
            a.service_title_ru AS service_title, a.partner_id, a.partner_name,
            a.specialist_id, sp.name AS specialist_name,
            r.rating, r.punctual, r.quality, r.tidy, r.comment, r.published, r.created_at, r.published_at
            """;

    static final String FROM = """
            FROM review r
            JOIN appointment_request a ON a.id = r.appointment_id
            LEFT JOIN specialist sp ON sp.id = a.specialist_id
            """;

    public static ReviewView map(ResultSet rs) throws SQLException {
        Boolean punctual = rs.getBoolean("punctual");
        if (rs.wasNull()) punctual = null;
        Boolean quality = rs.getBoolean("quality");
        if (rs.wasNull()) quality = null;
        Boolean tidy = rs.getBoolean("tidy");
        if (rs.wasNull()) tidy = null;
        return new ReviewView(
                rs.getObject("id", UUID.class),
                rs.getObject("appointment_id", UUID.class),
                "BK-" + rs.getLong("appointment_number"),
                rs.getString("service_title"),
                rs.getObject("partner_id", UUID.class),
                rs.getString("partner_name"),
                rs.getObject("specialist_id", UUID.class),
                rs.getString("specialist_name"),
                rs.getInt("rating"),
                punctual,
                quality,
                tidy,
                rs.getString("comment"),
                rs.getBoolean("published"),
                rs.getObject("created_at", OffsetDateTime.class),
                rs.getObject("published_at", OffsetDateTime.class));
    }
}
