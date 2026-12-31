package com.zangar.homeservices.orders.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.orders.application.OrderDtos.*;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** SQL of the customer's order list, history and completion confirmation. Every query is scoped by the customer's subject (from the token). */
@Repository
public class OrdersRepository {
    public static final Set<String> ACTIVE = Set.of("pending", "confirmed", "assigned", "accepted", "en_route", "arrived", "in_progress");
    public static final Set<String> CANCELLED = Set.of("cancelled", "declined");

    private final JdbcClient jdbc;

    public OrdersRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    public static String iso(OffsetDateTime t) { return t == null ? null : WireTime.iso(t); }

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
               OffsetDateTime decisionDeadline, boolean autoDeclined, String paymentState, int unreadChatMessages, int discountTenge) {}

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
                       EXISTS (SELECT 1 FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'auto_decline') AS auto_declined,
                       (SELECT pi.status FROM payment_intent pi WHERE pi.order_id = b.id AND pi.mode = 'direct'
                        ORDER BY (pi.confirmed_at IS NOT NULL OR pi.status = 'succeeded') DESC, pi.created_at DESC LIMIT 1) AS payment_state,
                       coalesce((SELECT d.discount_tenge FROM order_promo_discount(b.id) d), 0) AS promo_discount,
                       (SELECT count(*) FROM order_chat_message m WHERE m.booking_id = b.id AND m.author_role = 'specialist'
                        AND m.seq > coalesce((SELECT rc.read_seq FROM order_chat_receipt rc
                                              WHERE rc.booking_id = b.id AND rc.subject = b.consumer_subject), 0)) AS unread_chat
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
                rs.getObject("decision_deadline_at", OffsetDateTime.class), rs.getBoolean("auto_declined"),
                rs.getString("payment_state"), rs.getInt("unread_chat"), rs.getInt("promo_discount"));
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

    // ---- completion -------------------------------------------------------------------------------------------

    /** Inserts the confirmation; returns false when the booking was already confirmed (idempotent: nothing is overwritten). */
    public boolean insertCompletion(UUID booking, String consumer) {
        return jdbc.sql("INSERT INTO completion_confirmation(booking_id, consumer_subject) VALUES (:b, :c) ON CONFLICT (booking_id) DO NOTHING")
                .param("b", booking).param("c", consumer).update() == 1;
    }

    public Optional<CompletionView> completion(UUID booking) {
        return jdbc.sql("SELECT booking_id, confirmed_at FROM completion_confirmation WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new CompletionView(rs.getObject(1, UUID.class), WireTime.iso(rs.getObject(2, OffsetDateTime.class)))).optional();
    }
}
