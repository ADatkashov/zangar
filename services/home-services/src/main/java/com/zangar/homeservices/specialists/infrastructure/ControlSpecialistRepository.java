package com.zangar.homeservices.specialists.infrastructure;

import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequest;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.RequestCounts;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.SpecialistService;
import com.zangar.homeservices.web.ControlPage;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Specialist connection requests and specialist/service links as Control reads and changes them. */
@Repository
public class ControlSpecialistRepository {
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

    ControlSpecialistRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public static boolean sortable(String sort) {
        return SERVICE_SORT.containsKey(sort);
    }

    private ConnectionRequest requestRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new ConnectionRequest(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                rs.getString(5), rs.getString(6), rs.getString(7), rs.getObject(8, UUID.class), rs.getString(9), rs.getString(10),
                rs.getString(11), rs.getString(12), rs.getObject(13, OffsetDateTime.class), rs.getObject(14, OffsetDateTime.class));
    }

    public record Requests(List<ConnectionRequest> items, long total, RequestCounts counts) {}

    public Requests requests(String status, String text, UUID partnerId, String city, int limit, int offset) {
        String where = " " + """
                 WHERE (CAST(:st AS text) IS NULL OR r.status = :st)
                   AND (CAST(:partner AS uuid) IS NULL OR p.id = :partner)
                   AND (CAST(:city AS text) IS NULL OR EXISTS (SELECT 1 FROM service_offer c WHERE c.partner_id = p.id AND c.city = :city))
                   AND (:q = '' OR strpos(lower(concat_ws(' ', s.name, s.phone, s.specialty_ru, p.name)), lower(:q)) > 0)""";
        var items = jdbc.sql(REQUEST_COLUMNS + where + " ORDER BY r.created_at DESC, r.id DESC LIMIT :limit OFFSET :offset")
                .param("st", status).param("q", text).param("partner", partnerId).param("city", city).param("limit", limit).param("offset", offset)
                .query(this::requestRow).list();
        long total = jdbc.sql("SELECT count(*) FROM specialist_connection_request r JOIN specialist s ON s.id = r.specialist_id "
                        + "JOIN partner p ON p.id = s.partner_id" + where)
                .param("st", status).param("q", text).param("partner", partnerId).param("city", city).query(Long.class).single();
        RequestCounts counts = jdbc.sql("""
                SELECT count(*) FILTER (WHERE status = 'new'), count(*) FILTER (WHERE status = 'in_review'),
                       count(*) FILTER (WHERE status = 'approved'), count(*) FILTER (WHERE status = 'rejected')
                FROM specialist_connection_request""")
                .query((rs, n) -> new RequestCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new Requests(items, total, counts);
    }

    /** Current status and specialist of a request, with the row locked until the decision commits. */
    public Optional<Map.Entry<String, UUID>> lockRequest(UUID id) {
        return jdbc.sql("SELECT status, specialist_id FROM specialist_connection_request WHERE id = :id FOR UPDATE").param("id", id)
                .query((rs, n) -> Map.entry(rs.getString(1), rs.getObject(2, UUID.class))).optional();
    }

    public ConnectionRequest request(UUID id) {
        return jdbc.sql(REQUEST_COLUMNS + " WHERE r.id = :id").param("id", id).query(this::requestRow).single();
    }

    public void decide(UUID id, String decision, String note, boolean decided, String actor) {
        jdbc.sql("""
                UPDATE specialist_connection_request SET status = :st, reason = coalesce(:reason, reason),
                    decided_by = CASE WHEN :decided THEN :actor ELSE decided_by END,
                    decided_at = CASE WHEN :decided THEN current_timestamp ELSE decided_at END
                WHERE id = :id""")
                .param("id", id).param("st", decision).param("reason", note).param("decided", decided)
                .param("actor", actor).update();
    }

    public void verify(UUID specialist) {
        jdbc.sql("UPDATE specialist SET verified = true WHERE id = :s").param("s", specialist).update();
    }

    /** False when the account was already restricted. */
    public boolean restrict(UUID specialist) {
        return jdbc.sql("UPDATE specialist SET restricted = true WHERE id = :s AND NOT restricted").param("s", specialist).update() == 1;
    }

    /** {@code sort} must be {@link #sortable}; {@code st} is null, active or inactive. */
    public ControlPage<SpecialistService> services(String text, UUID specialistId, UUID categoryId, String st, String sort,
                                                   boolean descending, int limit, int offset) {
        String order = SERVICE_SORT.get(sort);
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

    public Optional<UUID> partnerOfSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT partner_id FROM specialist WHERE id = :id").param("id", specialistId)
                .query(UUID.class).optional();
    }

    public Optional<UUID> partnerOfOffer(UUID offerId) {
        return jdbc.sql("SELECT partner_id FROM service_offer WHERE id = :id").param("id", offerId)
                .query(UUID.class).optional();
    }

    public void setLink(UUID offerId, UUID specialistId, boolean active) {
        jdbc.sql("""
                INSERT INTO offer_specialist(offer_id, specialist_id, active) VALUES (:o, :s, :a)
                ON CONFLICT (offer_id, specialist_id) DO UPDATE SET active = EXCLUDED.active""")
                .param("o", offerId).param("s", specialistId).param("a", active).update();
    }
}
