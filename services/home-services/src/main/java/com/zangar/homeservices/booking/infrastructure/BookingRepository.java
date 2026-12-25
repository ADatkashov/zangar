package com.zangar.homeservices.booking.infrastructure;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.domain.BookingTime;
import com.zangar.homeservices.orders.application.OrderDtos;
import com.zangar.homeservices.reviews.application.ReviewDtos.*;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Booking persistence. Tenant (partner) scoping is a parameter of every partner-side method, never request input. */
@Repository
public class BookingRepository {
    public static final ZoneId ZONE = BookingTime.ZONE;

    private final JdbcClient jdbc;

    private final BookingEventRepository events;

    public BookingRepository(JdbcClient jdbc, BookingEventRepository events) {
        this.jdbc = jdbc;
        this.events = events;
    }

    public static String iso(OffsetDateTime t) { return BookingTime.iso(t); }

    public static String iso(Instant t) { return iso(t.atOffset(java.time.ZoneOffset.UTC)); }

    public static String isoOrNull(OffsetDateTime t) { return t == null ? null : iso(t); }

    public record Offer(UUID id, UUID partnerId, String title, int slotMinutes, LocalTime workStart, LocalTime workEnd,
                 String city, String priceType, int priceFrom, String currency, String imageKey) {}

    /** The bounding box of a city: south, west, north, east. Empty when the city has none configured. */
    public record CityBox(double south, double west, double north, double east) {
        public boolean contains(double lat, double lon) { return lat >= south && lat <= north && lon >= west && lon <= east; }
    }

    // ---- partners ----------------------------------------------------------------------------------------------

    public UUID createPartner(String name, String memberSubject) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)").param("id", id).param("name", name).update();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id) VALUES (:s, :p)").param("s", memberSubject).param("p", id).update();
        return id;
    }

    public com.zangar.homeservices.partners.application.PartnerAccess.Membership requireMembership(String subject) {
        return com.zangar.homeservices.partners.application.PartnerAccess.membership(jdbc, subject);
    }

    /** The specialist a member account is linked to (ADR 015 scope for STAFF), if any. */
    public Optional<UUID> memberSpecialist(String subject) {
        return jdbc.sql("SELECT specialist_id FROM partner_member WHERE subject = :s AND specialist_id IS NOT NULL").param("s", subject)
                .query(UUID.class).optional();
    }

    public Optional<UUID> partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject)
                .query(UUID.class).optional();
    }

    // ---- offers ------------------------------------------------------------------------------------------------

    public Optional<Offer> offerForBooking(UUID id) {
        return jdbc.sql("SELECT id, partner_id, title, slot_minutes, work_start, work_end, city, price_type, price_from, currency, image_key "
                        + "FROM service_offer WHERE active AND moderation_state = 'approved' AND id = :id")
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

    public Set<Instant> liveSlots(UUID offerId, Instant from, Instant to) {
        return Set.copyOf(jdbc.sql("""
                SELECT slot_start FROM booking_request
                WHERE offer_id = :o AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress') AND slot_start >= :f AND slot_start < :t""")
                .param("o", offerId).param("f", from.atOffset(java.time.ZoneOffset.UTC)).param("t", to.atOffset(java.time.ZoneOffset.UTC))
                .query((rs, n) -> rs.getObject(1, OffsetDateTime.class).toInstant()).list());
    }

    // ---- bookings ----------------------------------------------------------------------------------------------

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
                   (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'arrived' ORDER BY ev.id DESC LIMIT 1) AS arrived_at
            FROM booking_request b JOIN service_offer o ON o.id = b.offer_id
            LEFT JOIN specialist sp ON sp.id = b.specialist_id
            LEFT JOIN user_profile up ON up.subject = b.consumer_subject""";

    public record Row(BookingView view, UUID partnerId, String consumer, String key, UUID specialistId, String customerName, int slotMinutes, String startedAt, String acceptedAt, String enRouteAt, String arrivedAt) {}

    /** B2 masked customer name for partner/Pro views: first name + surname initial ("Айгерим Н."), never more. */
    static String maskedCustomerName(String displayName, String surname) {
        if (displayName == null || displayName.isBlank()) return null;
        String first = displayName.strip().split("\\s+")[0];
        if (surname == null || surname.isBlank()) return first;
        String initial = surname.strip().substring(0, 1).toUpperCase(java.util.Locale.ROOT);
        return first + " " + initial + ".";
    }

    private static Row bookingRow(ResultSet rs, int n) throws SQLException {
        OffsetDateTime slot = rs.getObject("slot_start", OffsetDateTime.class);
        BookingView v = new BookingView(rs.getObject("id", UUID.class), rs.getString("status"),
                rs.getObject("offer_id", UUID.class), rs.getString("title"), iso(slot), rs.getString("street"),
                rs.getString("apartment"), rs.getString("note"), iso(rs.getObject("created_at", OffsetDateTime.class)),
                iso(rs.getObject("updated_at", OffsetDateTime.class)), rs.getInt("version"), rs.getString("specialist_name"),
                rs.getString("order_number"), rs.getBoolean("urgent"), rs.getBoolean("materials_needed"), rs.getString("price_type"),
                (Integer) rs.getObject("price_from"), rs.getString("currency"), (Double) rs.getObject("latitude"),
                (Double) rs.getObject("longitude"), rs.getString("entrance"), rs.getString("floor"), rs.getString("address_comment"),
                rs.getInt("photo_count"), null,
                isoOrNull(rs.getObject("decision_deadline_at", OffsetDateTime.class)), rs.getString("cancel_reason_category"));
        return new Row(v, rs.getObject("partner_id", UUID.class), rs.getString("consumer_subject"), rs.getString("idempotency_key"),
                rs.getObject("specialist_id", UUID.class),
                maskedCustomerName(rs.getString("customer_display_name"), rs.getString("customer_surname")), rs.getInt("slot_minutes"),
                isoOrNull(rs.getObject("started_at", OffsetDateTime.class)),
                isoOrNull(rs.getObject("accepted_at", OffsetDateTime.class)),
                isoOrNull(rs.getObject("en_route_at", OffsetDateTime.class)),
                isoOrNull(rs.getObject("arrived_at", OffsetDateTime.class)));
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
                .param("note", blankToNull(b.note())).param("key", key)
                .param("deadline", decisionDeadline.atOffset(java.time.ZoneOffset.UTC)).param("duration", offer.slotMinutes())
                .param("urgent", Boolean.TRUE.equals(b.urgent())).param("materials", Boolean.TRUE.equals(b.materialsNeeded()))
                .param("ptype", offer.priceType()).param("pfrom", offer.priceFrom()).param("cur", offer.currency())
                .param("lat", b.latitude()).param("lon", b.longitude()).param("ent", blankToNull(b.entrance()))
                .param("floor", blankToNull(b.floor())).param("acomment", blankToNull(b.addressComment())).update();
        return id;
    }

    public static String blankToNull(String v) { return v == null || v.isBlank() ? null : v.strip(); }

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

    public List<PartnerBookingView> partnerBookings(UUID partnerId, String status) {
        var rows = jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR b.status = :s) "
                        + "ORDER BY b.urgent DESC, b.slot_start, b.id LIMIT 200")
                .param("p", partnerId).param("s", status).query(BookingRepository::bookingRow).list();
        var cancelledBy = events.cancelledByOf(rows.stream().map(Row::view).map(BookingView::id).toList());
        return rows.stream().map(r -> partnerView(r, cancelledBy.get(r.view().id()))).toList();
    }

    public Optional<PartnerBookingView> partnerBooking(UUID partnerId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND b.id = :id")
                .param("p", partnerId).param("id", id).query(BookingRepository::bookingRow).optional()
                .map(r -> partnerView(r, events.cancelledByOf(java.util.List.of(id)).get(id)));
    }

    // ---- lifecycle ---------------------------------------------------------------------------------------------

    /** Who may touch a row: every non-null field narrows the WHERE clause, so a scope can never be skipped by omission. */
    public record Scope(UUID partnerId, String consumer, UUID specialistId) {
        public static Scope ofPartner(UUID p) { return new Scope(p, null, null); }
        public static Scope ofConsumer(String c) { return new Scope(null, c, null); }
        public static Scope ofSpecialist(UUID s) { return new Scope(null, null, s); }
    }

    private static final String SCOPE_SQL = " AND (CAST(:sp AS uuid) IS NULL OR partner_id = :sp) "
            + "AND (CAST(:sc AS text) IS NULL OR consumer_subject = :sc) AND (CAST(:ss AS uuid) IS NULL OR specialist_id = :ss)";

    public Optional<String> statusOf(Scope scope, UUID id) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :id" + SCOPE_SQL)
                .param("id", id).param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId())
                .query(String.class).optional();
    }

    /**
     * Compare-and-set transition: succeeds only when the row is in one of {@code from}. Concurrent callers race on this single
     * UPDATE, exactly one wins; the version is bumped so clients can detect that the row changed.
     * @param specialist {@code keep} leaves the assignment, {@code CLEAR} removes it, anything else assigns.
     */
    public static final UUID KEEP = new UUID(0, 0), CLEAR = new UUID(0, 1);

    public boolean transition(Scope scope, UUID id, Collection<String> from, String to, UUID specialist) {
        return jdbc.sql("""
                UPDATE booking_request SET status = :to, version = version + 1, updated_at = current_timestamp,
                  specialist_id = CASE WHEN :spec = :keep THEN specialist_id WHEN :spec = :clear THEN NULL ELSE :spec END,
                  started_at = CASE WHEN :to = 'in_progress' THEN current_timestamp ELSE started_at END,
                  completed_at = CASE WHEN :to = 'completed' THEN current_timestamp ELSE completed_at END
                WHERE id = :id AND status IN (:from)""" + SCOPE_SQL)
                .param("to", to).param("spec", specialist).param("keep", KEEP).param("clear", CLEAR).param("id", id)
                .param("from", from).param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId())
                .update() == 1;
    }

    public boolean reschedule(Scope scope, UUID id, Collection<String> from, String to, Instant slot) {
        return jdbc.sql("""
                UPDATE booking_request SET slot_start = :slot, status = :to, version = version + 1, updated_at = current_timestamp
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

    // ---- specialists -------------------------------------------------------------------------------------------

    public boolean partnerExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM partner WHERE id = :id").param("id", id).query(Integer.class).single() > 0;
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

    public List<ProJobView> proJobs(UUID specialistId) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.specialist_id = :s AND b.status IN "
                        + "('assigned','accepted','en_route','arrived','in_progress','completed','cancelled') ORDER BY b.slot_start, b.id LIMIT 200")
                .param("s", specialistId).query(BookingRepository::bookingRow).list().stream().map(BookingRepository::proView).toList();
    }

    public Optional<ProJobView> proJob(UUID specialistId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.specialist_id = :s AND b.id = :id").param("s", specialistId).param("id", id)
                .query(BookingRepository::bookingRow).optional().map(BookingRepository::proView);
    }

    private static ProJobView proView(Row r) {
        BookingView v = r.view();
        String slotEnd;
        try {
            slotEnd = iso(OffsetDateTime.parse(v.slot()).plusMinutes(r.slotMinutes()));
        } catch (RuntimeException e) {
            slotEnd = null;
        }
        return new ProJobView(v.id(), v.status(), v.serviceTitle(), v.slot(), v.street(), v.apartment(), v.note(), v.version(),
                v.orderNumber(), v.urgent(), v.materialsNeeded(), v.photoCount(), v.latitude(), v.longitude(), v.cancelReasonCategory(),
                r.customerName(), slotEnd, r.startedAt(), r.acceptedAt(), r.enRouteAt(), r.arrivedAt());
    }

    /** Row lock on the booking: proposing an estimate and completing the job serialize on it, so a job never completes with an open estimate. */
    public void lockBooking(UUID id) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(Integer.class).optional();
    }

    // ---- reviews and completion -----------------------------------------------------------------------------------

    /** Throws DuplicateKeyException when the booking already has a review. */
    public void insertReview(UUID id, UUID booking, String consumer, int rating, String comment, boolean punctual, boolean quality, boolean tidy) {
        jdbc.sql("""
                INSERT INTO review(id, booking_id, consumer_subject, rating, comment, punctual, quality, tidy)
                VALUES (:id, :b, :c, :r, :m, :p, :q, :t)""")
                .param("id", id).param("b", booking).param("c", consumer).param("r", rating).param("m", comment)
                .param("p", punctual).param("q", quality).param("t", tidy).update();
    }

    /** The review without its photos (the service adds them): they live in their own table and need their own authorisation. */
    public Optional<ReviewView> review(UUID booking) {
        return jdbc.sql("SELECT id, booking_id, rating, comment, created_at, punctual, quality, tidy, published FROM review WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new ReviewView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getInt(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), new OrderDtos.ReviewCriteria(rs.getBoolean(6), rs.getBoolean(7), rs.getBoolean(8)),
                        rs.getBoolean(9), List.of())).optional();
    }

    /** Inserts the confirmation; returns false when the booking was already confirmed (idempotent: nothing is overwritten). */
    public boolean insertCompletion(UUID booking, String consumer) {
        return jdbc.sql("INSERT INTO completion_confirmation(booking_id, consumer_subject) VALUES (:b, :c) ON CONFLICT (booking_id) DO NOTHING")
                .param("b", booking).param("c", consumer).update() == 1;
    }

    public Optional<CompletionView> completion(UUID booking) {
        return jdbc.sql("SELECT booking_id, confirmed_at FROM completion_confirmation WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new CompletionView(rs.getObject(1, UUID.class), iso(rs.getObject(2, OffsetDateTime.class)))).optional();
    }

    /** Reviews of the specialist's jobs (newest first). No consumer identity is exposed. */
    public List<ProReviewView> proReviews(UUID specialistId) {
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, b.slot_start, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE b.specialist_id = :s ORDER BY r.created_at DESC, r.id LIMIT 200""")
                .param("s", specialistId)
                .query((rs, n) -> new ProReviewView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getInt(6), rs.getString(7),
                        rs.getObject(8, Boolean.class), rs.getObject(9, Boolean.class), rs.getObject(10, Boolean.class),
                        rs.getBoolean(11), iso(rs.getObject(12, OffsetDateTime.class)))).list();
    }
}
