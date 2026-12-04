package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** All SQL of the service. Tenant (partner) scoping is a parameter of every partner-side method, never request input. */
@Repository
class BookingRepository {
    static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    private static final DateTimeFormatter ISO = DateTimeFormatter.ISO_OFFSET_DATE_TIME;

    private final JdbcClient jdbc;

    BookingRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    static String iso(OffsetDateTime t) { return t.atZoneSameInstant(ZONE).toOffsetDateTime().format(ISO); }

    static String iso(Instant t) { return iso(t.atOffset(java.time.ZoneOffset.UTC)); }

    record Offer(UUID id, UUID partnerId, String title, int slotMinutes, LocalTime workStart, LocalTime workEnd) {}

    // ---- partners ----------------------------------------------------------------------------------------------

    UUID createPartner(String name, String memberSubject) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)").param("id", id).param("name", name).update();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id) VALUES (:s, :p)").param("s", memberSubject).param("p", id).update();
        return id;
    }

    Optional<UUID> partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject)
                .query(UUID.class).optional();
    }

    // ---- offers ------------------------------------------------------------------------------------------------

    private static ServiceView offerRow(ResultSet rs, int n) throws SQLException {
        String included = rs.getString("included");
        List<String> items = included.isEmpty() ? List.of() : Arrays.asList(included.split("\n"));
        BigDecimal rating = rs.getBigDecimal("rating");
        return new ServiceView(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                rs.getInt("price_from"), rs.getString("currency").trim(), rs.getString("city"),
                new Master(rs.getString("master_name"), rs.getString("master_photo_url"), rating, rs.getInt("reviews")),
                items, new Hours(rs.getObject("work_start", LocalTime.class).toString(), rs.getObject("work_end", LocalTime.class).toString()),
                rs.getInt("slot_minutes"));
    }

    private static final String OFFER_COLUMNS = "id, title, summary, price_from, currency, city, master_name, master_photo_url, "
            + "rating, reviews, included, work_start, work_end, slot_minutes";

    UUID createOffer(UUID partnerId, CreateOffer o) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, master_photo_url,
                  rating, reviews, included, work_start, work_end, slot_minutes)
                VALUES (:id, :partner, :city, :title, :summary, :price, :master, :photo, :rating, :reviews, :included,
                  :ws, :we, :slot)""")
                .param("id", id).param("partner", partnerId).param("city", o.city()).param("title", o.title())
                .param("summary", o.summary()).param("price", o.priceFrom()).param("master", o.masterName())
                .param("photo", o.masterPhotoUrl()).param("rating", o.rating()).param("reviews", o.reviews() == null ? 0 : o.reviews())
                .param("included", o.included() == null ? "" : String.join("\n", o.included()))
                .param("ws", o.workStart() == null ? LocalTime.of(9, 0) : o.workStart())
                .param("we", o.workEnd() == null ? LocalTime.of(20, 0) : o.workEnd())
                .param("slot", o.slotMinutes() == null ? 60 : o.slotMinutes()).update();
        return id;
    }

    List<ServiceView> activeOffers(String city) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE active AND city = :c ORDER BY created_at, id LIMIT 100")
                .param("c", city).query(BookingRepository::offerRow).list();
    }

    Optional<ServiceView> activeOffer(UUID id) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE active AND id = :id").param("id", id)
                .query(BookingRepository::offerRow).optional();
    }

    List<ServiceView> offersOf(UUID partnerId) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE partner_id = :p ORDER BY created_at, id")
                .param("p", partnerId).query(BookingRepository::offerRow).list();
    }

    /** Soft removal: the runtime role has no DELETE. Scoped to the partner; the catalog only lists active offers. */
    void deactivateOffer(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = :id AND partner_id = :p AND active")
                .param("id", id).param("p", partnerId).update();
    }

    Optional<ServiceView> offerOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE id = :id AND partner_id = :p")
                .param("id", id).param("p", partnerId).query(BookingRepository::offerRow).optional();
    }

    Optional<Offer> offerForBooking(UUID id) {
        return jdbc.sql("SELECT id, partner_id, title, slot_minutes, work_start, work_end FROM service_offer WHERE active AND id = :id")
                .param("id", id).query((rs, n) -> new Offer(rs.getObject("id", UUID.class), rs.getObject("partner_id", UUID.class),
                        rs.getString("title"), rs.getInt("slot_minutes"), rs.getObject("work_start", LocalTime.class),
                        rs.getObject("work_end", LocalTime.class))).optional();
    }

    Set<Instant> liveSlots(UUID offerId, Instant from, Instant to) {
        return Set.copyOf(jdbc.sql("""
                SELECT slot_start FROM booking_request
                WHERE offer_id = :o AND status IN ('pending','confirmed') AND slot_start >= :f AND slot_start < :t""")
                .param("o", offerId).param("f", from.atOffset(java.time.ZoneOffset.UTC)).param("t", to.atOffset(java.time.ZoneOffset.UTC))
                .query((rs, n) -> rs.getObject(1, OffsetDateTime.class).toInstant()).list());
    }

    // ---- bookings ----------------------------------------------------------------------------------------------

    private static final String BOOKING_SELECT = """
            SELECT b.id, b.status, b.offer_id, o.title, b.slot_start, b.street, b.apartment, b.note, b.created_at, b.updated_at,
                   b.partner_id, b.consumer_subject, b.idempotency_key
            FROM booking_request b JOIN service_offer o ON o.id = b.offer_id""";

    record Row(BookingView view, UUID partnerId, String consumer, String key) {}

    private static Row bookingRow(ResultSet rs, int n) throws SQLException {
        OffsetDateTime slot = rs.getObject("slot_start", OffsetDateTime.class);
        BookingView v = new BookingView(rs.getObject("id", UUID.class), rs.getString("status"),
                rs.getObject("offer_id", UUID.class), rs.getString("title"), iso(slot), rs.getString("street"),
                rs.getString("apartment"), rs.getString("note"), iso(rs.getObject("created_at", OffsetDateTime.class)),
                iso(rs.getObject("updated_at", OffsetDateTime.class)));
        return new Row(v, rs.getObject("partner_id", UUID.class), rs.getString("consumer_subject"), rs.getString("idempotency_key"));
    }

    /** Inserts a pending request. Throws DuplicateKeyException (slot or idempotency key) for the caller to classify. */
    UUID insertBooking(Offer offer, String consumer, Instant slot, CreateBooking b, String key) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, note, status, idempotency_key)
                VALUES (:id, :offer, :partner, :c, :slot, :street, :apt, :note, 'pending', :key)""")
                .param("id", id).param("offer", offer.id()).param("partner", offer.partnerId()).param("c", consumer)
                .param("slot", slot.atOffset(java.time.ZoneOffset.UTC)).param("street", b.street().strip()).param("apt", b.apartment().strip())
                .param("note", b.note() == null || b.note().isBlank() ? null : b.note().strip()).param("key", key).update();
        return id;
    }

    Optional<Row> byIdempotency(String consumer, String key) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.consumer_subject = :c AND b.idempotency_key = :k")
                .param("c", consumer).param("k", key).query(BookingRepository::bookingRow).optional();
    }

    Optional<BookingView> consumerBooking(String consumer, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.id = :id AND b.consumer_subject = :c").param("id", id).param("c", consumer)
                .query(BookingRepository::bookingRow).optional().map(Row::view);
    }

    List<BookingView> consumerBookings(String consumer) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.consumer_subject = :c ORDER BY b.created_at DESC, b.id LIMIT 100")
                .param("c", consumer).query(BookingRepository::bookingRow).list().stream().map(Row::view).toList();
    }

    /** Atomic transition guarded by the current status; returns false when the row is absent or in another status. */
    boolean consumerCancel(String consumer, UUID id) {
        return jdbc.sql("""
                UPDATE booking_request SET status = 'cancelled', updated_at = current_timestamp
                WHERE id = :id AND consumer_subject = :c AND status IN ('pending','confirmed')""")
                .param("id", id).param("c", consumer).update() == 1;
    }

    private static PartnerBookingView partnerView(Row r) {
        BookingView v = r.view();
        return new PartnerBookingView(v.id(), v.status(), v.serviceId(), v.serviceTitle(), v.slot(), v.street(),
                v.apartment(), v.note(), v.createdAt());
    }

    List<PartnerBookingView> partnerBookings(UUID partnerId, String status) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR b.status = :s) "
                        + "ORDER BY b.slot_start, b.id LIMIT 200")
                .param("p", partnerId).param("s", status).query(BookingRepository::bookingRow).list().stream()
                .map(BookingRepository::partnerView).toList();
    }

    Optional<PartnerBookingView> partnerBooking(UUID partnerId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND b.id = :id")
                .param("p", partnerId).param("id", id).query(BookingRepository::bookingRow).optional().map(BookingRepository::partnerView);
    }

    boolean partnerDecide(UUID partnerId, UUID id, String newStatus) {
        return jdbc.sql("""
                UPDATE booking_request SET status = :ns, updated_at = current_timestamp
                WHERE id = :id AND partner_id = :p AND status = 'pending'""")
                .param("ns", newStatus).param("id", id).param("p", partnerId).update() == 1;
    }
}
