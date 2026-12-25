package com.zangar.homeservices.orders.infrastructure;

import com.zangar.homeservices.booking.infrastructure.BookingRepository;
import com.zangar.homeservices.orders.application.OrderDtos;
import com.zangar.homeservices.orders.application.OrderDtos.*;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** SQL of the customer's order list, history and review photos. Every query is scoped by the customer's subject (from the token). */
@Repository
public class OrdersRepository {
    public static final Set<String> ACTIVE = Set.of("pending", "confirmed", "assigned", "accepted", "en_route", "arrived", "in_progress");
    public static final Set<String> CANCELLED = Set.of("cancelled", "declined");

    private final JdbcClient jdbc;

    public OrdersRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    public static String iso(OffsetDateTime t) { return t == null ? null : BookingRepository.iso(t); }

    /** Language column suffix from a validated fixed set. */
    static String lang(String l) { return "kk".equals(l) ? "kk" : "en".equals(l) ? "en" : "ru"; }

    private static String statusList(Set<String> statuses) {
        return statuses.stream().sorted().map(s -> "'" + s + "'").collect(java.util.stream.Collectors.joining(","));
    }

    /** Raw row of an order: everything a card needs plus what the detail adds. Presentation (image URLs, names) is done by the service. */
    public record Row(UUID id, String orderNumber, String status, UUID offerId, String title, String category, String imageKey, OffsetDateTime slot,
               int slotMinutes, String street, String apartment, String priceType, Integer priceFrom, String currency, int approvedTotal,
               int approvedCount, OffsetDateTime createdAt, OffsetDateTime completedAt, OffsetDateTime cancelledAt, String cancelReason,
               int version, UUID specialistId, String specialistName, Integer reviewRating, Boolean reviewPublished, String note, boolean urgent,
               boolean materialsNeeded, String entrance, String floor, String addressComment, OffsetDateTime sortKey,
               OffsetDateTime decisionDeadline, boolean autoDeclined) {}

    private static String select(String l) {
        return """
                SELECT b.id, b.order_number, b.status, b.offer_id,
                       CASE WHEN :l = 'ru' THEN o.title ELSE coalesce(CASE WHEN :l = 'kk' THEN o.title_kk ELSE o.title_en END, o.title) END AS title,
                       CASE WHEN :l = 'kk' THEN c.title_kk WHEN :l = 'en' THEN c.title_en ELSE c.title_ru END AS category,
                       coalesce((SELECT i.image_key FROM service_offer_image i WHERE i.offer_id = o.id AND i.available ORDER BY i.sort_order, i.id LIMIT 1), o.image_key) AS image_key,
                       b.slot_start, b.slot_minutes, b.street, b.apartment, b.price_type, b.price_from, b.currency,
                       (SELECT coalesce(sum(e.amount_tenge), 0) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_total,
                       (SELECT count(*) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_count,
                       b.created_at,
                       (SELECT max(ev.created_at) FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'complete' AND ev.to_status = 'completed') AS completed_at,
                       (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status IN ('cancelled', 'declined') ORDER BY ev.id DESC LIMIT 1) AS cancelled_at,
                       (SELECT ev.detail FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'cancel' AND ev.actor_role = 'consumer' AND ev.to_status = 'cancelled' ORDER BY ev.id DESC LIMIT 1) AS cancel_reason,
                       b.version, b.specialist_id, sp.name AS specialist_name, r.rating, r.published,
                       b.note, b.urgent, b.materials_needed, b.entrance, b.floor, b.address_comment, b.created_at AS sort_key,
                       b.decision_deadline_at,
                       EXISTS (SELECT 1 FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'auto_decline') AS auto_declined
                FROM booking_request b
                JOIN service_offer o ON o.id = b.offer_id
                LEFT JOIN service_category c ON c.id = o.category_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                LEFT JOIN review r ON r.booking_id = b.id""";
    }

    private static Row row(ResultSet rs, int n) throws SQLException {
        return new Row(rs.getObject("id", UUID.class), rs.getString("order_number"), rs.getString("status"), rs.getObject("offer_id", UUID.class),
                rs.getString("title"), rs.getString("category"), rs.getString("image_key"), rs.getObject("slot_start", OffsetDateTime.class),
                rs.getInt("slot_minutes"), rs.getString("street"), rs.getString("apartment"), rs.getString("price_type"),
                (Integer) rs.getObject("price_from"), rs.getString("currency"), rs.getInt("approved_total"), rs.getInt("approved_count"),
                rs.getObject("created_at", OffsetDateTime.class), rs.getObject("completed_at", OffsetDateTime.class),
                rs.getObject("cancelled_at", OffsetDateTime.class), rs.getString("cancel_reason"), rs.getInt("version"),
                rs.getObject("specialist_id", UUID.class), rs.getString("specialist_name"), (Integer) rs.getObject("rating"),
                (Boolean) rs.getObject("published"), rs.getString("note"), rs.getBoolean("urgent"), rs.getBoolean("materials_needed"),
                rs.getString("entrance"), rs.getString("floor"), rs.getString("address_comment"), rs.getObject("sort_key", OffsetDateTime.class),
                rs.getObject("decision_deadline_at", OffsetDateTime.class), rs.getBoolean("auto_declined"));
    }

    /** Escapes LIKE wildcards of a user's search text. */
    static String likePattern(String q) {
        return "%" + q.toLowerCase().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%";
    }

    private static String tabFilter(String tab) {
        return switch (tab) {
            case "active" -> " AND b.status IN (" + statusList(ACTIVE) + ")";
            case "completed" -> " AND b.status = 'completed'";
            case "cancelled" -> " AND b.status IN (" + statusList(CANCELLED) + ")";
            default -> throw new IllegalArgumentException(tab);
        };
    }

    private static final String SEARCH = """
             AND (CAST(:q AS text) IS NULL OR lower(b.order_number) LIKE :q ESCAPE '\\'
                  OR lower(o.title) LIKE :q ESCAPE '\\' OR lower(coalesce(o.title_kk, '')) LIKE :q ESCAPE '\\'
                  OR lower(coalesce(o.title_en, '')) LIKE :q ESCAPE '\\')""";

    /** A page, newest first. {@code after} is the (created_at, id) of the last row of the previous page. */
    public List<Row> page(String consumer, String tab, String q, String lang, OffsetDateTime afterAt, UUID afterId, int limit) {
        boolean cursor = afterAt != null;
        return jdbc.sql(select(lang) + " WHERE b.consumer_subject = :c" + tabFilter(tab) + SEARCH
                        + (cursor ? " AND (b.created_at, b.id) < (:at, :aid)" : "")
                        + " ORDER BY b.created_at DESC, b.id DESC LIMIT :n")
                .param("l", lang(lang)).param("c", consumer).param("q", q == null ? null : likePattern(q))
                .param("at", afterAt).param("aid", afterId).param("n", limit)
                .query(OrdersRepository::row).list();
    }

    public int total(String consumer, String tab, String q) {
        return jdbc.sql("SELECT count(*) FROM booking_request b JOIN service_offer o ON o.id = b.offer_id WHERE b.consumer_subject = :c"
                        + tabFilter(tab) + SEARCH)
                .param("c", consumer).param("q", q == null ? null : likePattern(q)).query(Integer.class).single();
    }

    public OrderCounts counts(String consumer) {
        return jdbc.sql("""
                SELECT count(*) FILTER (WHERE status IN (%s)), count(*) FILTER (WHERE status = 'completed'),
                       count(*) FILTER (WHERE status IN (%s))
                FROM booking_request WHERE consumer_subject = :c""".formatted(statusList(ACTIVE), statusList(CANCELLED)))
                .param("c", consumer).query((rs, n) -> new OrderCounts(rs.getInt(1), rs.getInt(2), rs.getInt(3))).single();
    }

    public Optional<Row> one(String consumer, UUID id, String lang) {
        return jdbc.sql(select(lang) + " WHERE b.consumer_subject = :c AND b.id = :id")
                .param("l", lang(lang)).param("c", consumer).param("id", id).query(OrdersRepository::row).optional();
    }

    // ---- detail parts ---------------------------------------------------------------------------------------------

    /** Real events of the order, oldest first. Photo bookkeeping events are not history. Actor identities never leave the server. */
    public List<OrderEvent> events(UUID booking) {
        return jdbc.sql("""
                SELECT action, to_status, created_at, actor_role, detail FROM booking_event
                WHERE booking_id = :b AND action NOT LIKE 'photo\\_%' ORDER BY id""")
                .param("b", booking).query((rs, n) -> {
                    String action = rs.getString(1), role = rs.getString(4), detail = rs.getString(5);
                    // Only what is safe and useful for the customer: the new slot, the master's public name, the customer's own reason,
                    // and the business's decline reason (B3: deliberately consumer-visible).
                    boolean visible = switch (action) {
                        case "reschedule", "assign" -> true;
                        case "decline" -> "business".equals(role);
                        case "cancel" -> "consumer".equals(role);
                        default -> false;
                    };
                    return new OrderEvent(action, rs.getString(2), iso(rs.getObject(3, OffsetDateTime.class)), role, visible ? detail : null);
                }).list();
    }

    public record MasterRow(String name, String photoKey, String specialty, boolean verified, BigDecimal rating, long reviews) {}

    public Optional<MasterRow> master(UUID specialist, String lang) {
        String l = lang(lang);
        String specialty = l.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + l + ", s.specialty_ru)";
        return jdbc.sql("SELECT s.name, s.photo_key, " + specialty + ", s.verified, rt.rating, coalesce(rt.n, 0)"
                        + " FROM specialist s LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                        + "   JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                        + "   WHERE b.specialist_id = s.id AND b.status = 'completed') rt ON true WHERE s.id = :id")
                .param("id", specialist)
                .query((rs, n) -> new MasterRow(rs.getString(1), rs.getString(2), rs.getString(3), rs.getBoolean(4), rs.getBigDecimal(5), rs.getLong(6)))
                .optional();
    }

    public List<OrderPhotoRef> workPhotos(UUID booking) {
        return jdbc.sql("SELECT id, kind, created_at FROM booking_photo WHERE booking_id = :b AND status = 'uploaded' ORDER BY created_at, id")
                .param("b", booking).query((rs, n) -> new OrderPhotoRef(rs.getObject(1, UUID.class), rs.getString(2), iso(rs.getObject(3, OffsetDateTime.class)))).list();
    }

    public boolean hasProposedEstimate(UUID booking) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM estimate WHERE booking_id = :b AND status = 'proposed')").param("b", booking).query(Boolean.class).single();
    }

    public Optional<DisputeBrief> latestDispute(UUID booking) {
        return jdbc.sql("SELECT id, reason, status, created_at FROM dispute WHERE booking_id = :b ORDER BY created_at DESC, id DESC LIMIT 1")
                .param("b", booking).query((rs, n) -> new DisputeBrief(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        iso(rs.getObject(4, OffsetDateTime.class)))).optional();
    }

    public Optional<String> completionConfirmedAt(UUID booking) {
        return jdbc.sql("SELECT confirmed_at FROM completion_confirmation WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> iso(rs.getObject(1, OffsetDateTime.class))).optional();
    }

    /** Estimate lines except withdrawn ones: a withdrawn price was never part of the estimate the customer saw as current. */
    public List<EstimateLine> estimateLines(UUID booking) {
        return jdbc.sql("SELECT id, kind, title, amount_tenge, note, status, created_at FROM estimate WHERE booking_id = :b AND status <> 'withdrawn' ORDER BY created_at, id")
                .param("b", booking).query((rs, n) -> new EstimateLine(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4),
                        rs.getString(5), rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)))).list();
    }

    // ---- review photos ---------------------------------------------------------------------------------------------

    public record ReviewPhoto(UUID id, String owner, UUID reviewId, String contentType, int sizeBytes, String storageKey, String status, OffsetDateTime createdAt) {}

    private static ReviewPhoto photoRow(ResultSet rs, int n) throws SQLException {
        return new ReviewPhoto(rs.getObject("id", UUID.class), rs.getString("owner_subject"), rs.getObject("review_id", UUID.class),
                rs.getString("content_type"), rs.getInt("size_bytes"), rs.getString("storage_key"), rs.getString("status"),
                rs.getObject("created_at", OffsetDateTime.class));
    }

    private static final String PHOTO_SELECT = "SELECT id, owner_subject, review_id, content_type, size_bytes, storage_key, status, created_at FROM review_photo ";

    /** Serialises one customer's photo reservations so the open-photo limit cannot be exceeded by concurrent requests. */
    public void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:k, 0))").param("k", "review-photo:" + owner).query(Object.class).optional();
    }

    public int openPhotos(String owner) {
        return jdbc.sql("SELECT count(*) FROM review_photo WHERE owner_subject = :o AND review_id IS NULL").param("o", owner).query(Integer.class).single();
    }

    public List<ReviewPhoto> stalePhotos(String owner, Instant cutoff) {
        return jdbc.sql(PHOTO_SELECT + "WHERE owner_subject = :o AND review_id IS NULL AND created_at < :c")
                .param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).query(OrdersRepository::photoRow).list();
    }

    public void insertPhoto(UUID id, String owner, String contentType, int size, String key) {
        jdbc.sql("INSERT INTO review_photo(id, owner_subject, content_type, size_bytes, storage_key) VALUES (:id, :o, :c, :s, :k)")
                .param("id", id).param("o", owner).param("c", contentType).param("s", size).param("k", key).update();
    }

    public Optional<ReviewPhoto> photo(UUID id) { return jdbc.sql(PHOTO_SELECT + "WHERE id = :id").param("id", id).query(OrdersRepository::photoRow).optional(); }

    public Optional<ReviewPhoto> ownPhoto(String owner, UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner).query(OrdersRepository::photoRow).optional();
    }

    public boolean markPhotoUploaded(UUID id) {
        return jdbc.sql("UPDATE review_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'").param("id", id).update() == 1;
    }

    public boolean deleteOpenPhoto(String owner, UUID id) {
        return jdbc.sql("DELETE FROM review_photo WHERE id = :id AND owner_subject = :o AND review_id IS NULL").param("id", id).param("o", owner).update() == 1;
    }

    /** Attaches exactly the listed photos (own, uploaded, not yet used) to the review; false when any of them does not qualify. */
    public boolean attachPhotos(String owner, UUID review, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        int n = jdbc.sql("UPDATE review_photo SET review_id = :r WHERE owner_subject = :o AND review_id IS NULL AND status = 'uploaded' AND id IN (:ids)")
                .param("r", review).param("o", owner).param("ids", ids).update();
        return n == ids.size();
    }

    public List<ReviewPhoto> photosOfReview(UUID review) {
        return jdbc.sql(PHOTO_SELECT + "WHERE review_id = :r AND status = 'uploaded' ORDER BY created_at, id").param("r", review).query(OrdersRepository::photoRow).list();
    }

    public Optional<ReviewPhoto> photoOfReview(UUID review, UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id AND review_id = :r AND status = 'uploaded'").param("id", id).param("r", review).query(OrdersRepository::photoRow).optional();
    }

    public static List<OrderDtos.ReviewPhotoView> photoViews(List<ReviewPhoto> photos) {
        List<OrderDtos.ReviewPhotoView> out = new ArrayList<>();
        for (ReviewPhoto p : photos) out.add(view(p));
        return out;
    }

    public static OrderDtos.ReviewPhotoView view(ReviewPhoto p) {
        return new OrderDtos.ReviewPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), iso(p.createdAt()));
    }
}
