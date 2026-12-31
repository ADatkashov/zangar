package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.BookingLifecycle;
import com.zangar.homeservices.booking.domain.BookingScope;
import com.zangar.homeservices.booking.domain.CityBox;
import com.zangar.homeservices.booking.domain.CustomerName;
import com.zangar.homeservices.booking.domain.Offer;
import com.zangar.homeservices.shared.OrderAmount;
import com.zangar.homeservices.shared.Texts;
import com.zangar.homeservices.shared.WireTime;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Booking persistence. Tenant (partner) scoping is a parameter of every partner-side method, never request input. */
@Repository
public class BookingRepository {
    private final JdbcClient jdbc;

    private final BookingEventRepository events;

    public BookingRepository(JdbcClient jdbc, BookingEventRepository events) {
        this.jdbc = jdbc;
        this.events = events;
    }

    public Optional<Offer> offerForBooking(UUID id) {
        return jdbc.sql("SELECT id, partner_id, title, slot_minutes, work_start, work_end, city, price_type, "
                        + "offer_price(id, price_type, price_from) AS price_from, currency, image_key "
                        + "FROM service_offer WHERE active AND moderation_state = 'approved' AND id = :id"
                        + " AND " + OfferAvailability.SQL)
                .param("id", id).query(BookingRepository::bookingOfferRow).optional();
    }

    /** After the booking scope check, keep the original duration when validating the new time. */
    public Optional<Offer> offerForReschedule(UUID bookingId) {
        return jdbc.sql("""
                SELECT o.id, o.partner_id, o.title, b.slot_minutes, o.work_start, o.work_end, o.city, o.price_type,
                       o.price_from, o.currency, o.image_key
                FROM service_offer o JOIN booking_request b ON b.offer_id = o.id
                WHERE o.active AND b.id = :id""")
                .param("id", bookingId).query(BookingRepository::bookingOfferRow).optional();
    }

    private static Offer bookingOfferRow(ResultSet rs, int n) throws SQLException {
        return new Offer(rs.getObject("id", UUID.class), rs.getObject("partner_id", UUID.class),
                rs.getString("title"), rs.getInt("slot_minutes"), rs.getObject("work_start", LocalTime.class),
                rs.getObject("work_end", LocalTime.class), rs.getString("city"), rs.getString("price_type"),
                rs.getInt("price_from"), rs.getString("currency"), rs.getString("image_key"));
    }

    public Optional<CityBox> cityBox(String slug) {
        return jdbc.sql("SELECT south, west, north, east FROM city WHERE slug = :s AND south IS NOT NULL").param("s", slug)
                .query((rs, n) -> new CityBox(rs.getDouble("south"), rs.getDouble("west"), rs.getDouble("north"), rs.getDouble("east"))).optional();
    }

    public Optional<UUID> assignedSpecialist(UUID bookingId) {
        return jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :id AND specialist_id IS NOT NULL")
                .param("id", bookingId).query(UUID.class).optional();
    }

    public boolean startsAt(UUID bookingId, Instant slot) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE id = :id AND slot_start = :s)")
                .param("id", bookingId).param("s", slot.atOffset(java.time.ZoneOffset.UTC)).query(Boolean.class).single();
    }

    public Set<Instant> liveSlots(UUID offerId, Instant from, Instant to) {
        return Set.copyOf(jdbc.sql("""
                SELECT slot_start FROM booking_request
                WHERE offer_id = :o AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress') AND slot_start >= :f AND slot_start < :t""")
                .param("o", offerId).param("f", from.atOffset(java.time.ZoneOffset.UTC)).param("t", to.atOffset(java.time.ZoneOffset.UTC))
                .query((rs, n) -> rs.getObject(1, OffsetDateTime.class).toInstant()).list());
    }

    private static final String BOOKING_SELECT = """
            SELECT b.id, b.status, b.offer_id, o.title, b.slot_start, b.slot_minutes, b.street, b.apartment, b.note, b.created_at, b.updated_at,
                   b.partner_id, b.consumer_subject, b.idempotency_key, b.version, b.specialist_id, sp.name AS specialist_name,
                   b.order_number, b.urgent, b.materials_needed, b.price_type, b.price_from, b.currency, b.latitude, b.longitude,
                   b.entrance, b.floor, b.address_comment, b.decision_deadline_at, b.cancel_reason_category,
                   up.display_name AS customer_display_name, up.surname AS customer_surname,
                   (SELECT count(*) FROM order_photo ph WHERE ph.booking_id = b.id AND ph.status = 'uploaded') AS photo_count,
                   (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'in_progress' ORDER BY ev.id DESC LIMIT 1) AS started_at,
                   (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'accepted' ORDER BY ev.id DESC LIMIT 1) AS accepted_at,
                   (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'en_route' ORDER BY ev.id DESC LIMIT 1) AS en_route_at,
                   (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'arrived' ORDER BY ev.id DESC LIMIT 1) AS arrived_at,
                   """ + OrderAmount.SQL + """
                    AS agreed_tenge,
                   (SELECT sum(pi.amount_tenge - pi.refunded_tenge) FROM payment_intent pi
                     WHERE pi.order_id = b.id AND pi.status IN ('succeeded', 'partially_refunded', 'refunded')) AS paid_tenge,
                   (SELECT max(coalesce(pi.confirmed_at, pi.updated_at)) FROM payment_intent pi
                     WHERE pi.order_id = b.id AND pi.status IN ('succeeded', 'partially_refunded', 'refunded')) AS paid_at
            FROM booking_request b JOIN service_offer o ON o.id = b.offer_id
            LEFT JOIN specialist sp ON sp.id = b.specialist_id
            LEFT JOIN user_profile up ON up.subject = b.consumer_subject""";

    public record Row(BookingView view, UUID partnerId, String consumer, String key, UUID specialistId, String customerName, int slotMinutes, String startedAt, String acceptedAt, String enRouteAt, String arrivedAt, Long agreedTenge, Long paidTenge, String paidAt) {}

    private static Row bookingRow(ResultSet rs, int n) throws SQLException {
        OffsetDateTime slot = rs.getObject("slot_start", OffsetDateTime.class);
        BookingView v = new BookingView(rs.getObject("id", UUID.class), rs.getString("status"),
                rs.getObject("offer_id", UUID.class), rs.getString("title"), WireTime.iso(slot), rs.getString("street"),
                rs.getString("apartment"), rs.getString("note"), WireTime.iso(rs.getObject("created_at", OffsetDateTime.class)),
                WireTime.iso(rs.getObject("updated_at", OffsetDateTime.class)), rs.getInt("version"), rs.getString("specialist_name"),
                rs.getString("order_number"), rs.getBoolean("urgent"), rs.getBoolean("materials_needed"), rs.getString("price_type"),
                (Integer) rs.getObject("price_from"), rs.getString("currency"), (Double) rs.getObject("latitude"),
                (Double) rs.getObject("longitude"), rs.getString("entrance"), rs.getString("floor"), rs.getString("address_comment"),
                rs.getInt("photo_count"), null,
                WireTime.isoOrNull(rs.getObject("decision_deadline_at", OffsetDateTime.class)), rs.getString("cancel_reason_category"));
        return new Row(v, rs.getObject("partner_id", UUID.class), rs.getString("consumer_subject"), rs.getString("idempotency_key"),
                rs.getObject("specialist_id", UUID.class),
                CustomerName.mask(rs.getString("customer_display_name"), rs.getString("customer_surname")), rs.getInt("slot_minutes"),
                WireTime.isoOrNull(rs.getObject("started_at", OffsetDateTime.class)),
                WireTime.isoOrNull(rs.getObject("accepted_at", OffsetDateTime.class)),
                WireTime.isoOrNull(rs.getObject("en_route_at", OffsetDateTime.class)),
                WireTime.isoOrNull(rs.getObject("arrived_at", OffsetDateTime.class)),
                wholeTenge(rs, "agreed_tenge"), wholeTenge(rs, "paid_tenge"),
                WireTime.isoOrNull(rs.getObject("paid_at", OffsetDateTime.class)));
    }

    private static Long wholeTenge(ResultSet rs, String column) throws SQLException {
        long value = rs.getLong(column);
        return rs.wasNull() ? null : value;
    }

    /** Inserts a pending request. Throws DuplicateKeyException (slot or idempotency key) for the caller to classify. */
    public UUID insertBooking(Offer offer, String consumer, Instant slot, CreateBooking b, String key, Instant decisionDeadline) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, note, status, idempotency_key,
                    urgent, materials_needed, price_type, price_from, currency, latitude, longitude, entrance, floor, address_comment, decision_deadline_at, slot_minutes)
                VALUES (:id, :offer, :partner, :c, :slot, :street, :apt, :note, 'pending', :key,
                    :urgent, :materials, :ptype, :pfrom, :cur, :lat, :lon, :ent, :floor, :acomment, :deadline, :duration)""")
                .param("id", id).param("offer", offer.id()).param("partner", offer.partnerId()).param("c", consumer)
                .param("slot", slot.atOffset(java.time.ZoneOffset.UTC)).param("street", b.street().strip()).param("apt", b.apartment().strip())
                .param("note", Texts.blankToNull(b.note())).param("key", key)
                .param("deadline", decisionDeadline.atOffset(java.time.ZoneOffset.UTC)).param("duration", offer.slotMinutes())
                .param("urgent", Boolean.TRUE.equals(b.urgent())).param("materials", Boolean.TRUE.equals(b.materialsNeeded()))
                .param("ptype", offer.priceType()).param("pfrom", offer.priceFrom()).param("cur", offer.currency())
                .param("lat", b.latitude()).param("lon", b.longitude()).param("ent", Texts.blankToNull(b.entrance()))
                .param("floor", Texts.blankToNull(b.floor())).param("acomment", Texts.blankToNull(b.addressComment())).update();
        return id;
    }

    public Optional<Row> byIdempotency(String consumer, String key) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.consumer_subject = :c AND b.idempotency_key = :k")
                .param("c", consumer).param("k", key).query(BookingRepository::bookingRow).optional();
    }

    public Optional<BookingView> consumerBooking(String consumer, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.id = :id AND b.consumer_subject = :c").param("id", id).param("c", consumer)
                .query(BookingRepository::bookingRow).optional().map(Row::view);
    }

    public List<BookingView> consumerBookings(String consumer) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.consumer_subject = :c ORDER BY b.created_at DESC, b.id LIMIT 100")
                .param("c", consumer).query(BookingRepository::bookingRow).list().stream().map(Row::view).toList();
    }

    private static PartnerBookingView partnerView(Row r, String cancelledBy) {
        BookingView v = r.view();
        return new PartnerBookingView(v.id(), v.status(), v.serviceId(), v.serviceTitle(), v.slot(), v.street(),
                v.apartment(), v.note(), v.createdAt(), v.version(), r.specialistId(), v.specialistName(),
                v.orderNumber(), v.urgent(), v.materialsNeeded(), v.photoCount(),
                v.priceType(), v.priceFrom(), v.currency(), cancelledBy, v.latitude(), v.longitude(),
                v.decisionDeadline(), v.cancelReasonCategory(), r.customerName(), r.slotMinutes());
    }

    private static final String CLOSED = "b.status IN ('completed','declined','cancelled')";

    /**
     * Open bookings first (urgent, then soonest), then closed ones newest first, so the 200-row cap only ever cuts old
     * history. {@code specialistId} narrows the list before the cap; null lists the whole company.
     */
    public List<PartnerBookingView> partnerBookings(UUID partnerId, String status, UUID specialistId) {
        var rows = jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR b.status = :s) "
                        + "AND (CAST(:sp AS uuid) IS NULL OR b.specialist_id = :sp) "
                        + "ORDER BY (" + CLOSED + "), (b.urgent AND NOT " + CLOSED + ") DESC, "
                        + "CASE WHEN " + CLOSED + " THEN NULL ELSE b.slot_start END, b.slot_start DESC, b.id LIMIT 200")
                .param("p", partnerId).param("s", status).param("sp", specialistId).query(BookingRepository::bookingRow).list();
        var cancelledBy = events.cancelledByOf(rows.stream().map(Row::view).map(BookingView::id).toList());
        return rows.stream().map(r -> partnerView(r, cancelledBy.get(r.view().id()))).toList();
    }

    public Optional<PartnerBookingView> partnerBooking(UUID partnerId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND b.id = :id")
                .param("p", partnerId).param("id", id).query(BookingRepository::bookingRow).optional()
                .map(r -> partnerView(r, events.cancelledByOf(java.util.List.of(id)).get(id)));
    }

    private static final String SCOPE_SQL = " AND (CAST(:sp AS uuid) IS NULL OR partner_id = :sp) "
            + "AND (CAST(:sc AS text) IS NULL OR consumer_subject = :sc) AND (CAST(:ss AS uuid) IS NULL OR specialist_id = :ss)";

    public Optional<String> statusOf(BookingScope scope, UUID id) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :id" + SCOPE_SQL)
                .param("id", id).param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId())
                .query(String.class).optional();
    }

    /**
     * Compare-and-set transition: succeeds only when the row is in one of {@code from}. Concurrent callers race on this single
     * UPDATE, exactly one wins; the version is bumped so clients can detect that the row changed.
     * @param specialist {@code keep} leaves the assignment, {@code CLEAR} removes it, anything else assigns.
     */
    public boolean transition(BookingScope scope, UUID id, Collection<String> from, String to, UUID specialist) {
        return jdbc.sql("""
                UPDATE booking_request SET status = :to, version = version + 1, updated_at = current_timestamp,
                  specialist_id = CASE WHEN :spec = :keep THEN specialist_id WHEN :spec = :clear THEN NULL ELSE :spec END,
                  started_at = CASE WHEN :to = 'in_progress' THEN current_timestamp ELSE started_at END,
                  completed_at = CASE WHEN :to = 'completed' THEN current_timestamp ELSE completed_at END
                WHERE id = :id AND status IN (:from)""" + SCOPE_SQL)
                .param("to", to).param("spec", specialist).param("keep", BookingLifecycle.KEEP).param("clear", BookingLifecycle.CLEAR).param("id", id)
                .param("from", from).param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId())
                .update() == 1;
    }

    public boolean reschedule(BookingScope scope, UUID id, Collection<String> from, String to, Instant slot) {
        return jdbc.sql("""
                UPDATE booking_request SET slot_start = :slot, status = :to, version = version + 1, updated_at = current_timestamp,
                    -- a pending request keeps its full window after a move and is still declined at the visit time at the latest
                    decision_deadline_at = CASE WHEN status = 'pending' AND decision_deadline_at IS NOT NULL THEN LEAST(:slot, GREATEST(
                        decision_deadline_at, created_at + make_interval(mins =>
                            (SELECT decision_window_minutes FROM control_order_policy WHERE id = 1)))) ELSE decision_deadline_at END
                WHERE id = :id AND status IN (:from)""" + SCOPE_SQL)
                .param("slot", slot.atOffset(java.time.ZoneOffset.UTC)).param("to", to).param("id", id).param("from", from)
                .param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId()).update() == 1;
    }

    public Optional<UUID> offerIdOf(UUID bookingId) {
        return jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :id").param("id", bookingId).query(UUID.class).optional();
    }

    public boolean bookingExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :id").param("id", id).query(Integer.class).single() > 0;
    }

    /** Stores the structured cancellation category on the row (B5); the free text never lands here. */
    public void setCancelReasonCategory(UUID bookingId, String category) {
        jdbc.sql("UPDATE booking_request SET cancel_reason_category = :c WHERE id = :id")
                .param("c", category).param("id", bookingId).update();
    }

    /** Pending requests past their decision deadline, oldest first; [partnerId]/[consumer] narrow the sweep. */
    public List<UUID> duePendingIds(Instant now, UUID partnerId, String consumer, int limit) {
        return jdbc.sql("""
                        SELECT id FROM booking_request
                        WHERE status = 'pending' AND decision_deadline_at IS NOT NULL AND decision_deadline_at <= :now
                          AND city_open(city_id)
                          AND (CAST(:p AS uuid) IS NULL OR partner_id = :p)
                          AND (CAST(:c AS text) IS NULL OR consumer_subject = :c)
                        ORDER BY decision_deadline_at, id LIMIT :n""")
                .param("now", now.atOffset(java.time.ZoneOffset.UTC)).param("p", partnerId).param("c", consumer).param("n", limit)
                .query(UUID.class).list();
    }

    /** CAS expiry of one pending request (the sweeper and the lazy paths race on this single UPDATE). */
    public boolean expirePending(UUID id, Instant now) {
        return jdbc.sql("""
                        UPDATE booking_request SET status = 'declined', version = version + 1, updated_at = current_timestamp
                        WHERE id = :id AND status = 'pending' AND decision_deadline_at IS NOT NULL AND decision_deadline_at <= :now""")
                .param("id", id).param("now", now.atOffset(java.time.ZoneOffset.UTC)).update() == 1;
    }

    /** At most 200 jobs in slot order: current work is kept first, the rest is the newest history. */
    public List<ProJobView> proJobs(UUID specialistId) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.specialist_id = :s AND b.status IN "
                        + "('assigned','accepted','en_route','arrived','in_progress','completed','cancelled') "
                        + "ORDER BY b.status IN ('completed','cancelled'), "
                        + "CASE WHEN b.status NOT IN ('completed','cancelled') THEN b.slot_start END, b.slot_start DESC, b.id LIMIT 200")
                .param("s", specialistId).query(BookingRepository::bookingRow).list().stream()
                .sorted(Comparator.comparing((Row r) -> OffsetDateTime.parse(r.view().slot()).toInstant()).thenComparing(r -> r.view().id().toString()))
                .map(BookingRepository::proView).toList();
    }

    public Optional<ProJobView> proJob(UUID specialistId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.specialist_id = :s AND b.id = :id").param("s", specialistId).param("id", id)
                .query(BookingRepository::bookingRow).optional().map(BookingRepository::proView);
    }

    private static ProJobView proView(Row r) {
        BookingView v = r.view();
        String slotEnd;
        try {
            slotEnd = WireTime.iso(OffsetDateTime.parse(v.slot()).plusMinutes(r.slotMinutes()));
        } catch (RuntimeException e) {
            slotEnd = null;
        }
        return new ProJobView(v.id(), v.status(), v.serviceTitle(), v.slot(), v.street(), v.apartment(), v.note(), v.version(),
                v.orderNumber(), v.urgent(), v.materialsNeeded(), v.photoCount(), v.latitude(), v.longitude(), v.cancelReasonCategory(),
                r.customerName(), slotEnd, r.startedAt(), r.acceptedAt(), r.enRouteAt(), r.arrivedAt(),
                r.agreedTenge(), r.paidTenge(), r.paidAt());
    }

    /** Taken before a status is read for the history, so the recorded previous status is the one replaced. */
    public void lockForTransition(UUID id) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id FOR NO KEY UPDATE").param("id", id).query(Integer.class).optional();
    }

    /** Row lock on the booking: proposing an estimate and completing the job serialize on it, so a job never completes with an open estimate. */
    public void lockBooking(UUID id) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(Integer.class).optional();
    }
}
