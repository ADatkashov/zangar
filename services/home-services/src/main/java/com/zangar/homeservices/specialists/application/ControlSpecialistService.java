package com.zangar.homeservices.specialists.application;

import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequest;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequestPage;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.RequestCounts;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.SpecialistService;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Specialist connection requests: approving verifies the specialist, rejecting restricts the account (both reversible through the
 * existing verification and restriction endpoints). Decisions are final here: a decided request is never reopened.
 */
@Service
public class ControlSpecialistService {
    private static final String REQUEST_COLUMNS = """
            SELECT r.id, r.specialist_id, s.name, s.phone, s.specialty_ru, s.specialty_kk, s.specialty_en, p.id, p.name,
                   (SELECT min(o.city) FROM service_offer o WHERE o.partner_id = s.partner_id),
                   r.status, r.reason, r.created_at, r.decided_at
            FROM specialist_connection_request r
            JOIN specialist s ON s.id = r.specialist_id
            JOIN partner p ON p.id = s.partner_id""";

    private static final Map<String, String> SERVICE_SORT = Map.of(
            "title", "lower(o.title)", "specialist", "lower(s.name)", "price", "o.price_from",
            "duration", "o.slot_minutes", "rating", "rt.avg");

    private final JdbcClient jdbc;

    public ControlSpecialistService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private ConnectionRequest requestRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new ConnectionRequest(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getString(5), rs.getString(6), rs.getString(7), rs.getObject(8, UUID.class), rs.getString(9), rs.getString(10),
                rs.getString(11), rs.getString(12), rs.getObject(13, OffsetDateTime.class), rs.getObject(14, OffsetDateTime.class));
    }

    @Transactional(readOnly = true)
    public ConnectionRequestPage requests(String status, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        if (status != null && !status.isEmpty() && !Set.of("new", "in_review", "approved", "rejected").contains(status)) {
            throw ControlQuery.invalid("Unknown status");
        }
        status = status == null || status.isEmpty() ? null : status;
        String text = ControlQuery.text(q);
        String where = " " + """
                 WHERE (CAST(:st AS text) IS NULL OR r.status = :st)
                   AND (:q = '' OR strpos(lower(concat_ws(' ', s.name, s.phone, s.specialty_ru, p.name)), lower(:q)) > 0)""";
        var items = jdbc.sql(REQUEST_COLUMNS + where + " ORDER BY r.created_at DESC, r.id DESC LIMIT :limit OFFSET :offset")
                .param("st", status).param("q", text).param("limit", limit).param("offset", offset)
                .query(this::requestRow).list();
        long total = jdbc.sql("SELECT count(*) FROM specialist_connection_request r JOIN specialist s ON s.id = r.specialist_id "
                        + "JOIN partner p ON p.id = s.partner_id" + where)
                .param("st", status).param("q", text).query(Long.class).single();
        RequestCounts counts = jdbc.sql("""
                SELECT count(*) FILTER (WHERE status = 'new'), count(*) FILTER (WHERE status = 'in_review'),
                       count(*) FILTER (WHERE status = 'approved'), count(*) FILTER (WHERE status = 'rejected')
                FROM specialist_connection_request""")
                .query((rs, n) -> new RequestCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new ConnectionRequestPage(total, counts, items);
    }

    @Transactional
    public ConnectionRequest decide(Jwt actor, UUID id, String decision, String reason) {
        var current = jdbc.sql("SELECT status, specialist_id FROM specialist_connection_request WHERE id = :id FOR UPDATE").param("id", id)
                .query((rs, n) -> Map.entry(rs.getString(1), rs.getObject(2, UUID.class))).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "request_not_found", "Connection request not found"));
        String note = ControlQuery.blankToNull(reason);
        if ("rejected".equals(decision) && note == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A rejection needs a reason");
        }
        if (!current.getKey().equals(decision)) {
            if ("approved".equals(current.getKey()) || "rejected".equals(current.getKey())) {
                throw new ApiException(HttpStatus.CONFLICT, "request_decided", "The request is already decided");
            }
            apply(actor, id, current.getValue(), decision, note);
        }
        return jdbc.sql(REQUEST_COLUMNS + " WHERE r.id = :id").param("id", id).query(this::requestRow).single();
    }

    private void apply(Jwt actor, UUID id, UUID specialist, String decision, String note) {
        boolean decided = !"in_review".equals(decision);
        jdbc.sql("""
                UPDATE specialist_connection_request SET status = :st, reason = coalesce(:reason, reason),
                    decided_by = CASE WHEN :decided THEN :actor ELSE decided_by END,
                    decided_at = CASE WHEN :decided THEN current_timestamp ELSE decided_at END
                WHERE id = :id""")
                .param("id", id).param("st", decision).param("reason", note).param("decided", decided)
                .param("actor", actor.getSubject()).update();
        if ("approved".equals(decision)) {
            jdbc.sql("UPDATE specialist SET verified = true, restricted = false WHERE id = :s").param("s", specialist).update();
        } else if ("rejected".equals(decision)) {
            jdbc.sql("UPDATE specialist SET restricted = true WHERE id = :s").param("s", specialist).update();
        }
        ControlAudit.record(jdbc, actor, "specialist_request." + decision, id);
    }

    @Transactional(readOnly = true)
    public ControlPage<SpecialistService> services(String q, UUID specialistId, UUID categoryId, String status, String sort,
                                            boolean descending, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        String order = SERVICE_SORT.get(sort == null || sort.isBlank() ? "title" : sort);
        if (order == null) {
            throw ControlQuery.invalid("Unknown sort");
        }
        String text = ControlQuery.text(q);
        String from = " " + """
                 FROM offer_specialist os
                 JOIN service_offer o ON o.id = os.offer_id
                 JOIN specialist s ON s.id = os.specialist_id
                 LEFT JOIN service_category c ON c.id = o.category_id
                 LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS avg, count(*) AS cnt FROM review r
                                    JOIN booking_request b ON b.id = r.booking_id
                                    WHERE b.specialist_id = s.id AND r.published AND b.status = 'completed') rt ON true
                 WHERE (CAST(:spec AS uuid) IS NULL OR s.id = :spec)
                   AND (CAST(:cat AS uuid) IS NULL OR o.category_id = :cat)
                   AND (CAST(:st AS text) IS NULL OR ((o.active AND os.active) = (:st = 'active')))
                   AND (:q = '' OR strpos(lower(concat_ws(' ', o.title, s.name)), lower(:q)) > 0)""";
        String st = switch (status == null ? "" : status) {
            case "" -> null;
            case "active", "inactive" -> status;
            default -> throw ControlQuery.invalid("Unknown status");
        };
        var items = jdbc.sql("""
                SELECT o.id, o.title, o.category_id, c.title_ru, c.title_kk, c.title_en, s.id, s.name, s.verified, rt.avg, rt.cnt,
                       o.price_from, o.currency, o.slot_minutes, CASE WHEN o.active AND os.active THEN 'active' ELSE 'inactive' END"""
                + from + " ORDER BY " + order + (descending ? " DESC" : " ASC") + " NULLS LAST, o.id, s.id LIMIT :limit OFFSET :offset")
                .param("spec", specialistId).param("cat", categoryId).param("st", st).param("q", text)
                .param("limit", limit).param("offset", offset)
                .query((rs, n) -> new SpecialistService(rs.getObject(1, UUID.class), rs.getString(2), rs.getObject(3, UUID.class),
                        rs.getString(4), rs.getString(5), rs.getString(6), rs.getObject(7, UUID.class), rs.getString(8),
                        rs.getBoolean(9), rs.getBigDecimal(10), rs.getLong(11), rs.getInt(12), rs.getString(13).trim(),
                        rs.getInt(14), rs.getString(15))).list();
        long total = jdbc.sql("SELECT count(*)" + from)
                .param("spec", specialistId).param("cat", categoryId).param("st", st).param("q", text)
                .query(Long.class).single();
        return new ControlPage<>(total, items);
    }

    /** Idempotent link/unlink. Unlinking keeps the row (history); both sides must belong to the same partner. */
    @Transactional
    public void setLink(Jwt actor, UUID specialistId, UUID offerId, boolean active) {
        UUID specialistPartner = jdbc.sql("SELECT partner_id FROM specialist WHERE id = :id").param("id", specialistId)
                .query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        UUID offerPartner = jdbc.sql("SELECT partner_id FROM service_offer WHERE id = :id").param("id", offerId)
                .query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        if (!specialistPartner.equals(offerPartner)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "partner_mismatch", "The specialist and the service belong to different partners");
        }
        jdbc.sql("""
                INSERT INTO offer_specialist(offer_id, specialist_id, active) VALUES (:o, :s, :a)
                ON CONFLICT (offer_id, specialist_id) DO UPDATE SET active = EXCLUDED.active""")
                .param("o", offerId).param("s", specialistId).param("a", active).update();
        ControlAudit.record(jdbc, actor, active ? "specialist_service.link" : "specialist_service.unlink", specialistId + "/" + offerId);
    }
}
