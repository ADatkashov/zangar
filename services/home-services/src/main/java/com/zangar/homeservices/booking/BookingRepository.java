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
import java.util.Collection;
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
    private final PhotoStorage storage;

    BookingRepository(JdbcClient jdbc, PhotoStorage storage) { this.jdbc = jdbc; this.storage = storage; }

    static String iso(OffsetDateTime t) { return t.atZoneSameInstant(ZONE).toOffsetDateTime().format(ISO); }

    static String iso(Instant t) { return iso(t.atOffset(java.time.ZoneOffset.UTC)); }

    static String isoOrNull(OffsetDateTime t) { return t == null ? null : iso(t); }

    record Offer(UUID id, UUID partnerId, String title, int slotMinutes, LocalTime workStart, LocalTime workEnd,
                 String city, String priceType, int priceFrom, String currency, String imageKey) {}

    /** The bounding box of a city: south, west, north, east. Empty when the city has none configured. */
    record CityBox(double south, double west, double north, double east) {
        boolean contains(double lat, double lon) { return lat >= south && lat <= north && lon >= west && lon <= east; }
    }

    // ---- partners ----------------------------------------------------------------------------------------------

    UUID createPartner(String name, String memberSubject) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)").param("id", id).param("name", name).update();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id) VALUES (:s, :p)").param("s", memberSubject).param("p", id).update();
        return id;
    }

    Optional<com.zangar.homeservices.security.PartnerAccess.Membership> membershipOf(String subject) {
        return jdbc.sql("SELECT partner_id, role FROM partner_member WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new com.zangar.homeservices.security.PartnerAccess.Membership(rs.getObject("partner_id", UUID.class),
                        com.zangar.homeservices.security.PartnerRole.valueOf(rs.getString("role")))).optional();
    }

    /** The specialist a member account is linked to (ADR 015 scope for STAFF), if any. */
    Optional<UUID> memberSpecialist(String subject) {
        return jdbc.sql("SELECT specialist_id FROM partner_member WHERE subject = :s AND specialist_id IS NOT NULL").param("s", subject)
                .query(UUID.class).optional();
    }

    Optional<UUID> partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", subject)
                .query(UUID.class).optional();
    }

    // ---- offers ------------------------------------------------------------------------------------------------

    /** Short-lived cover URL; null when storage is not enabled or no cover exists - never the raw key dressed as a URL. */
    private String coverUrl(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (com.zangar.homeservices.web.ApiException e) {
            return null;
        }
    }

    private ServiceView offerRow(ResultSet rs, int n) throws SQLException {
        String included = rs.getString("included");
        List<String> items = included.isEmpty() ? List.of() : Arrays.asList(included.split("\n"));
        BigDecimal rating = rs.getBigDecimal("rating");
        return new ServiceView(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                rs.getInt("price_from"), rs.getString("currency").trim(), rs.getString("city"),
                new Master(rs.getString("master_name"), rs.getString("master_photo_url"), rating, rs.getInt("reviews")),
                items, new Hours(rs.getObject("work_start", LocalTime.class).toString(), rs.getObject("work_end", LocalTime.class).toString()),
                rs.getInt("slot_minutes"), rs.getBoolean("active"), rs.getObject("category_id", UUID.class),
                coverUrl(rs.getString("cover_key")));
    }

    private static final String OFFER_COLUMNS = "id, title, summary, price_from, currency, city, master_name, master_photo_url, "
            + "rating, reviews, included, work_start, work_end, slot_minutes, active, category_id, "
            + "coalesce((SELECT i.image_key FROM service_offer_image i WHERE i.offer_id = service_offer.id AND i.available ORDER BY i.sort_order, i.id LIMIT 1), image_key) AS cover_key";

    UUID createOffer(UUID partnerId, CreateOffer o) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, master_photo_url,
                  rating, reviews, included, work_start, work_end, slot_minutes, category_id)
                VALUES (:id, :partner, :city, :title, :summary, :price, :master, :photo, :rating, :reviews, :included,
                  :ws, :we, :slot, :cat)""")
                .param("id", id).param("partner", partnerId).param("city", o.city()).param("title", o.title())
                .param("summary", o.summary()).param("price", o.priceFrom()).param("master", o.masterName())
                .param("photo", o.masterPhotoUrl()).param("rating", o.rating()).param("reviews", o.reviews() == null ? 0 : o.reviews())
                .param("included", o.included() == null ? "" : String.join("\n", o.included()))
                .param("ws", o.workStart() == null ? LocalTime.of(9, 0) : o.workStart())
                .param("we", o.workEnd() == null ? LocalTime.of(20, 0) : o.workEnd())
                .param("slot", o.slotMinutes() == null ? 60 : o.slotMinutes()).param("cat", o.categoryId()).update();
        return id;
    }

    List<CategoryView> categories(boolean onlyActive) {
        return jdbc.sql("SELECT id, title_ru, title_kk, title_en, sort_order, active FROM service_category"
                        + (onlyActive ? " WHERE active" : "") + " ORDER BY sort_order, title_en, id")
                .query((rs, n) -> new CategoryView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getBoolean(6))).list();
    }

    boolean categoryActive(UUID id) {
        return jdbc.sql("SELECT count(*) FROM service_category WHERE id = :id AND active").param("id", id).query(Long.class).single() > 0;
    }

    UUID createCategory(CategoryInput c) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_category(id, title_ru, title_kk, title_en, sort_order, active) VALUES (:id, :ru, :kk, :en, :o, :a)")
                .param("id", id).param("ru", c.titleRu().strip()).param("kk", c.titleKk().strip()).param("en", c.titleEn().strip())
                .param("o", c.sortOrder() == null ? 100 : c.sortOrder()).param("a", c.active() == null || c.active()).update();
        return id;
    }

    boolean updateCategory(UUID id, CategoryInput c) {
        return jdbc.sql("UPDATE service_category SET title_ru = :ru, title_kk = :kk, title_en = :en, sort_order = :o, active = :a WHERE id = :id")
                .param("id", id).param("ru", c.titleRu().strip()).param("kk", c.titleKk().strip()).param("en", c.titleEn().strip())
                .param("o", c.sortOrder() == null ? 100 : c.sortOrder()).param("a", c.active() == null || c.active()).update() > 0;
    }

    /** Control's catalog: every offer with its partner, including inactive ones. */
    List<ControlServiceView> controlServices() {
        return jdbc.sql("SELECT o.id, o.title, p.name, o.city, o.price_from, o.active, o.category_id, o.featured, o.created_at "
                        + "FROM service_offer o JOIN partner p ON p.id = o.partner_id ORDER BY o.featured DESC, o.active DESC, p.name, o.title, o.id LIMIT 500")
                .query((rs, n) -> new ControlServiceView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getBoolean(6), rs.getObject(7, UUID.class), rs.getBoolean(8),
                        iso(rs.getObject(9, OffsetDateTime.class)))).list();
    }

    /** Control moderates the catalog: deactivating hides the offer from customers; existing orders are untouched. */
    boolean setOfferActive(UUID id, boolean active) {
        return jdbc.sql("UPDATE service_offer SET active = :a WHERE id = :id").param("id", id).param("a", active).update() > 0;
    }

    /** Group by booking creation month, including only currently published ratings of completed bookings. */
    PerformanceReport performance(UUID specialist, UUID partner, Instant instant) {
        var month = java.time.YearMonth.from(instant.atZone(ZONE));
        String scope = specialist == null ? "b.partner_id" : "b.specialist_id";
        String sql = """
                WITH jobs AS (
                    SELECT date_trunc('month', b.created_at AT TIME ZONE 'Asia/Almaty')::date AS cohort,
                           b.status = 'completed' AS completed, b.status = 'cancelled' AS cancelled,
                           b.created_at BETWEEN :since AND :until AS recent, r.rating, r.punctual, r.quality, r.tidy
                    FROM booking_request b
                    LEFT JOIN review r ON r.booking_id = b.id AND r.published AND b.status = 'completed'
                    WHERE %s = :owner
                )
                SELECT cohort, count(*) AS orders, count(*) FILTER (WHERE completed) AS finished,
                       count(rating) AS reviews, round(avg(rating), 2) AS rating,
                       count(*) FILTER (WHERE rating = 1), count(*) FILTER (WHERE rating = 2),
                       count(*) FILTER (WHERE rating = 3), count(*) FILTER (WHERE rating = 4),
                       count(*) FILTER (WHERE rating = 5),
                       count(*) FILTER (WHERE recent) AS recent_orders,
                       count(*) FILTER (WHERE recent AND completed) AS recent_completed,
                       count(*) FILTER (WHERE recent AND cancelled) AS recent_cancelled,
                       count(*) FILTER (WHERE punctual) AS punctual,
                       count(*) FILTER (WHERE quality) AS quality,
                       count(*) FILTER (WHERE tidy) AS tidy
                FROM jobs GROUP BY GROUPING SETS ((), (cohort))
                HAVING grouping(cohort) = 1 OR cohort BETWEEN :first AND :last
                ORDER BY cohort NULLS FIRST
                """.formatted(scope);
        return jdbc.sql(sql).param("owner", specialist == null ? partner : specialist)
                .param("since", instant.minus(java.time.Duration.ofDays(30)).atZone(ZONE).toOffsetDateTime())
                .param("until", instant.atZone(ZONE).toOffsetDateTime())
                .param("first", month.minusMonths(5).atDay(1)).param("last", month.atDay(1))
                .query(rs -> {
                    rs.next();
                    long total = rs.getLong("orders"), completed = rs.getLong("finished"), reviews = rs.getLong("reviews");
                    BigDecimal rating = rs.getBigDecimal("rating");
                    long orders30 = rs.getLong("recent_orders"), completed30 = rs.getLong("recent_completed");
                    long cancelled30 = rs.getLong("recent_cancelled"), punctual = rs.getLong("punctual");
                    long quality = rs.getLong("quality"), tidy = rs.getLong("tidy");
                    var stars = List.of(rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9), rs.getLong(10));
                    var months = new java.util.ArrayList<PerformanceMonth>();
                    for (int i = 5; i >= 0; i--) months.add(new PerformanceMonth(month.minusMonths(i).toString(), 0, 0, null));
                    while (rs.next()) {
                        var cohort = java.time.YearMonth.from(rs.getObject("cohort", java.time.LocalDate.class));
                        int index = (int) java.time.temporal.ChronoUnit.MONTHS.between(month.minusMonths(5), cohort);
                        months.set(index, new PerformanceMonth(cohort.toString(), rs.getLong("finished"),
                                rs.getLong("reviews"), rs.getBigDecimal("rating")));
                    }
                    return new PerformanceReport(total, completed, reviews, rating, orders30, completed30,
                            cancelled30, punctual, quality, tidy, stars, months);
                });
    }

    /** One statement gives the dashboard a consistent snapshot without returning customer or order identifiers. */
    DashboardSummary dashboard(Instant instant) {
        var now = instant.atZone(ZONE);
        var start = now.toLocalDate().minusDays(59).atStartOfDay(ZONE);
        return jdbc.sql("""
                WITH totals AS (
                    SELECT count(DISTINCT consumer_subject) AS clients,
                           count(*) FILTER (WHERE status NOT IN ('completed','declined','cancelled')
                               AND slot_start < :asOf) AS attention,
                           (SELECT count(*) FROM partner) AS partners
                    FROM booking_request
                ), recent AS (
                    SELECT status, created_at AT TIME ZONE 'Asia/Almaty' AS local_at
                    FROM booking_request WHERE created_at >= :start AND created_at <= :asOf
                ), grouped AS (
                    SELECT CAST(:today AS date) - local_at::date AS days_ago,
                           CASE WHEN local_at::date >= CAST(:today AS date) - 1
                                THEN extract(hour FROM local_at)::int ELSE 0 END AS hour_no,
                           status, count(*) AS orders
                    FROM recent GROUP BY 1, 2, 3
                )
                SELECT * FROM totals LEFT JOIN grouped ON true ORDER BY days_ago, hour_no, status
                """).param("asOf", now.toOffsetDateTime()).param("today", now.toLocalDate())
                .param("start", start.toOffsetDateTime()).query(rs -> {
                    rs.next();
                    long clients = rs.getLong("clients"), attention = rs.getLong("attention"), partners = rs.getLong("partners");
                    var buckets = new java.util.ArrayList<DashboardBucket>();
                    do {
                        String status = rs.getString("status");
                        if (status != null) buckets.add(new DashboardBucket(rs.getInt("days_ago"), rs.getInt("hour_no"),
                                status, rs.getLong("orders")));
                    } while (rs.next());
                    return new DashboardSummary(iso(instant), attention, clients, partners, buckets);
                });
    }

    /** One snapshot, including global KPIs and a count even for empty or out-of-range pages. */
    ControlClientPage clientPage(String q, String activity, String sort, int limit, int offset) {
        String order = switch (sort) {
            case "name" -> "lower(display_name) ASC NULLS LAST";
            case "orders" -> "orders DESC";
            case "first" -> "first_at DESC";
            default -> "last_at DESC";
        };
        String sql = """
                WITH customers AS (
                    SELECT b.consumer_subject AS subject, p.display_name, count(*) AS orders,
                           max(b.created_at) AS last_at, min(b.created_at) AS first_at,
                           max(b.created_at) >= now() - interval '720 hours' AS active,
                           min(b.created_at) >= now() - interval '168 hours' AS recent
                    FROM booking_request b LEFT JOIN user_profile p ON p.subject = b.consumer_subject
                    GROUP BY b.consumer_subject, p.display_name
                ), filtered AS (
                    SELECT * FROM customers
                    WHERE (strpos(lower(subject), lower(:q)) > 0 OR strpos(lower(coalesce(display_name, '')), lower(:q)) > 0)
                      AND (:activity = 'all' OR (:activity = 'active' AND active)
                        OR (:activity = 'inactive' AND NOT active) OR (:activity = 'recent' AND recent))
                ), totals AS (
                    SELECT count(*) AS total, count(*) FILTER (WHERE active) AS active_count,
                           count(*) FILTER (WHERE recent) AS recent_count, (SELECT count(*) FROM filtered) AS matched
                    FROM customers
                ), page AS (
                    SELECT * FROM filtered ORDER BY %s, subject LIMIT :limit OFFSET :offset
                )
                SELECT * FROM totals LEFT JOIN page ON true ORDER BY %s, subject
                """.formatted(order, order);
        return jdbc.sql(sql).param("q", q).param("activity", activity).param("limit", limit).param("offset", offset)
                .query(rs -> {
                    rs.next();
                    long total = rs.getLong("total"), active = rs.getLong("active_count");
                    long recent = rs.getLong("recent_count"), matched = rs.getLong("matched");
                    var items = new java.util.ArrayList<ControlClientView>();
                    do {
                        String subject = rs.getString("subject");
                        if (subject != null) items.add(new ControlClientView(subject, rs.getString("display_name"), rs.getInt("orders"),
                                iso(rs.getObject("last_at", OffsetDateTime.class)), iso(rs.getObject("first_at", OffsetDateTime.class))));
                    } while (rs.next());
                    return new ControlClientPage(total, active, recent, matched, items);
                });
    }

    /** Customers who placed orders: profile name when set, order count and the latest order time. No phone, address or order content. */
    List<ControlClientView> controlClients() {
        return jdbc.sql("""
                SELECT b.consumer_subject, up.display_name, count(*), max(b.created_at), min(b.created_at)
                FROM booking_request b LEFT JOIN user_profile up ON up.subject = b.consumer_subject
                GROUP BY b.consumer_subject, up.display_name ORDER BY max(b.created_at) DESC LIMIT 500""")
                .query((rs, n) -> new ControlClientView(rs.getString(1), rs.getString(2), rs.getInt(3),
                        iso(rs.getObject(4, OffsetDateTime.class)), iso(rs.getObject(5, OffsetDateTime.class)))).list();
    }

    boolean specialistExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE id = :id").param("id", id).query(Long.class).single() > 0;
    }

    /** Control's global specialists list: every partner's staff, newest first. The Keycloak subject never leaves the service. */
    List<ControlSpecialistView> controlSpecialists() {
        return jdbc.sql("""
                SELECT s.id, s.name, s.partner_id, p.name, s.subject IS NOT NULL, s.active, s.verified, s.restricted,
                       s.created_at, s.phone, s.specialty_ru, s.specialty_kk, s.specialty_en, s.available
                FROM specialist s JOIN partner p ON p.id = s.partner_id
                ORDER BY s.created_at DESC, s.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlSpecialistView(rs.getObject(1, UUID.class), rs.getString(2),
                        rs.getObject(3, UUID.class), rs.getString(4), rs.getBoolean(5), rs.getBoolean(6),
                        rs.getBoolean(7), rs.getBoolean(8), iso(rs.getObject(9, OffsetDateTime.class)),
                        rs.getString(10), rs.getString(11), rs.getString(12), rs.getString(13),
                        rs.getBoolean(14))).list();
    }

    List<ServiceView> activeOffers(String city, UUID category) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE active AND city = :c AND (CAST(:cat AS uuid) IS NULL OR category_id = :cat) ORDER BY created_at, id LIMIT 100")
                .param("c", city).param("cat", category).query(this::offerRow).list();
    }

    Optional<ServiceView> activeOffer(UUID id) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE active AND id = :id").param("id", id)
                .query(this::offerRow).optional();
    }

    List<ServiceView> offersOf(UUID partnerId) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE partner_id = :p ORDER BY created_at, id")
                .param("p", partnerId).query(this::offerRow).list();
    }

    /** Soft removal: the runtime role has no DELETE. Scoped to the partner; the catalog only lists active offers. */
    void deactivateOffer(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = :id AND partner_id = :p AND active")
                .param("id", id).param("p", partnerId).update();
    }

    /** Scoped to the partner. Returns false when the offer is not theirs (or does not exist). */
    boolean updateOffer(UUID partnerId, UUID id, UpdateOffer o, LocalTime ws, LocalTime we, int slot) {
        return jdbc.sql("""
                UPDATE service_offer SET title = :title, summary = :summary, price_from = :price, master_name = :master,
                  included = :included, work_start = :ws, work_end = :we, slot_minutes = :slot, category_id = :cat
                WHERE id = :id AND partner_id = :p""")
                .param("id", id).param("p", partnerId).param("title", o.title().strip()).param("summary", o.summary().strip())
                .param("price", o.priceFrom()).param("master", o.masterName().strip())
                .param("included", o.included() == null ? "" : String.join("\n", o.included()))
                .param("ws", ws).param("we", we).param("slot", slot).param("cat", o.categoryId()).update() > 0;
    }

    void activateOffer(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET active = true WHERE id = :id AND partner_id = :p AND NOT active")
                .param("id", id).param("p", partnerId).update();
    }

    /** Future requests that still occupy a slot of this offer: the grid must not move under them. */
    long openFutureBookings(UUID offerId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE offer_id = :o AND slot_start > current_timestamp "
                + "AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')")
                .param("o", offerId).query(Long.class).single();
    }

    Optional<ServiceView> offerOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE id = :id AND partner_id = :p")
                .param("id", id).param("p", partnerId).query(this::offerRow).optional();
    }

    Optional<Offer> offerForBooking(UUID id) {
        return jdbc.sql("SELECT id, partner_id, title, slot_minutes, work_start, work_end, city, price_type, price_from, currency, image_key "
                        + "FROM service_offer WHERE active AND id = :id")
                .param("id", id).query(BookingRepository::bookingOfferRow).optional();
    }

    /** After the booking scope check, keep the original duration when validating the new time. */
    Optional<Offer> offerForReschedule(UUID bookingId) {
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

    Optional<CityBox> cityBox(String slug) {
        return jdbc.sql("SELECT south, west, north, east FROM city WHERE slug = :s AND south IS NOT NULL").param("s", slug)
                .query((rs, n) -> new CityBox(rs.getDouble("south"), rs.getDouble("west"), rs.getDouble("north"), rs.getDouble("east"))).optional();
    }

    Optional<String> offerImageKey(UUID offerId) {
        return jdbc.sql("SELECT image_key FROM service_offer WHERE id = :id AND image_key IS NOT NULL").param("id", offerId).query(String.class).optional();
    }

    Set<Instant> liveSlots(UUID offerId, Instant from, Instant to) {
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

    record Row(BookingView view, UUID partnerId, String consumer, String key, UUID specialistId, String customerName, int slotMinutes, String startedAt, String acceptedAt, String enRouteAt, String arrivedAt) {}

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
    UUID insertBooking(Offer offer, String consumer, Instant slot, CreateBooking b, String key, Instant decisionDeadline) {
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

    static String blankToNull(String v) { return v == null || v.isBlank() ? null : v.strip(); }

    // ---- problem photos (the customer's own, before and after the order exists) ----------------------------------

    record ProblemPhoto(UUID id, String ownerSubject, UUID bookingId, String contentType, int sizeBytes, String storageKey, String status,
                        OffsetDateTime createdAt) {}

    private static ProblemPhoto problemPhoto(ResultSet rs, int n) throws SQLException {
        return new ProblemPhoto(rs.getObject("id", UUID.class), rs.getString("owner_subject"), rs.getObject("booking_id", UUID.class),
                rs.getString("content_type"), rs.getInt("size_bytes"), rs.getString("storage_key"), rs.getString("status"),
                rs.getObject("created_at", OffsetDateTime.class));
    }

    private static final String PHOTO_COLUMNS = "id, owner_subject, booking_id, content_type, size_bytes, storage_key, status, created_at";

    /** Serialises one customer's photo writes so the per-checkout limit cannot be exceeded by concurrent requests. */
    void lockOwner(String owner) {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext(:o))").param("o", "order-photo:" + owner).query().singleRow();
    }

    long openProblemPhotos(String owner) {
        return jdbc.sql("SELECT count(*) FROM order_photo WHERE owner_subject = :o AND booking_id IS NULL").param("o", owner).query(Long.class).single();
    }

    /** Unattached photos older than the cutoff: reserved but never used. */
    List<ProblemPhoto> staleProblemPhotos(String owner, Instant cutoff) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE owner_subject = :o AND booking_id IS NULL AND created_at < :c")
                .param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).query(BookingRepository::problemPhoto).list();
    }

    void insertProblemPhoto(UUID id, String owner, String contentType, int size, String key) {
        jdbc.sql("INSERT INTO order_photo(id, owner_subject, content_type, size_bytes, storage_key) VALUES (:id, :o, :ct, :sz, :k)")
                .param("id", id).param("o", owner).param("ct", contentType).param("sz", size).param("k", key).update();
    }

    Optional<ProblemPhoto> problemPhoto(UUID id) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE id = :id").param("id", id).query(BookingRepository::problemPhoto).optional();
    }

    /** The owner's photo, whether still unattached or attached to one of their orders. Another user's id reads as missing. */
    Optional<ProblemPhoto> ownProblemPhoto(String owner, UUID id) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE id = :id AND owner_subject = :o").param("id", id).param("o", owner)
                .query(BookingRepository::problemPhoto).optional();
    }

    boolean markProblemPhotoUploaded(UUID id) {
        return jdbc.sql("UPDATE order_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                .param("id", id).update() > 0;
    }

    /** Only an unattached photo can be removed; one that belongs to an order stays with the order. */
    boolean deleteOpenProblemPhoto(String owner, UUID id) {
        return jdbc.sql("DELETE FROM order_photo WHERE id = :id AND owner_subject = :o AND booking_id IS NULL").param("id", id).param("o", owner).update() > 0;
    }

    /** Attaches exactly these uploaded, unattached photos of the owner to the order; false if any of them does not qualify. */
    boolean attachProblemPhotos(String owner, UUID bookingId, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        int n = jdbc.sql("UPDATE order_photo SET booking_id = :b WHERE owner_subject = :o AND booking_id IS NULL AND status = 'uploaded' AND id IN (:ids)")
                .param("b", bookingId).param("o", owner).param("ids", ids).update();
        return n == ids.size();
    }

    List<ProblemPhoto> problemPhotosOf(UUID bookingId) {
        return jdbc.sql("SELECT " + PHOTO_COLUMNS + " FROM order_photo WHERE booking_id = :b AND status = 'uploaded' ORDER BY created_at, id")
                .param("b", bookingId).query(BookingRepository::problemPhoto).list();
    }

    // ---- unfinished checkout ---------------------------------------------------------------------------------------

    Optional<String> draft(String owner, UUID offerId) {
        return jdbc.sql("SELECT payload::text FROM order_draft WHERE owner_subject = :o AND offer_id = :f").param("o", owner).param("f", offerId)
                .query(String.class).optional();
    }

    void putDraft(String owner, UUID offerId, String json) {
        jdbc.sql("""
                INSERT INTO order_draft(owner_subject, offer_id, payload) VALUES (:o, :f, CAST(:p AS jsonb))
                ON CONFLICT (owner_subject, offer_id) DO UPDATE SET payload = EXCLUDED.payload, updated_at = current_timestamp""")
                .param("o", owner).param("f", offerId).param("p", json).update();
    }

    void deleteDraft(String owner, UUID offerId) {
        jdbc.sql("DELETE FROM order_draft WHERE owner_subject = :o AND offer_id = :f").param("o", owner).param("f", offerId).update();
    }

    void deleteOldDrafts(String owner, Instant cutoff) {
        jdbc.sql("DELETE FROM order_draft WHERE owner_subject = :o AND updated_at < :c").param("o", owner).param("c", cutoff.atOffset(java.time.ZoneOffset.UTC)).update();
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

    private static PartnerBookingView partnerView(Row r, String cancelledBy) {
        BookingView v = r.view();
        return new PartnerBookingView(v.id(), v.status(), v.serviceId(), v.serviceTitle(), v.slot(), v.street(),
                v.apartment(), v.note(), v.createdAt(), v.version(), r.specialistId(), v.specialistName(),
                v.orderNumber(), v.urgent(), v.materialsNeeded(), v.photoCount(),
                v.priceType(), v.priceFrom(), v.currency(), cancelledBy, v.latitude(), v.longitude(),
                v.decisionDeadline(), v.cancelReasonCategory(), r.customerName(), r.slotMinutes());
    }

    /** Actor role of the latest cancellation event per booking, for the rows that were cancelled. */
    private java.util.Map<UUID, String> cancelledByOf(java.util.Collection<UUID> bookingIds) {
        if (bookingIds.isEmpty()) return java.util.Map.of();
        var rows = jdbc.sql("""
                        SELECT booking_id, actor_role FROM booking_event
                        WHERE booking_id IN (:ids) AND to_status = 'cancelled' ORDER BY id DESC""")
                .param("ids", bookingIds)
                .query((rs, n) -> new java.util.AbstractMap.SimpleEntry<>(rs.getObject(1, UUID.class), rs.getString(2))).list();
        var byBooking = new java.util.LinkedHashMap<UUID, String>();
        for (var row : rows) byBooking.putIfAbsent(row.getKey(), row.getValue());
        return byBooking;
    }

    List<PartnerBookingView> partnerBookings(UUID partnerId, String status) {
        var rows = jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR b.status = :s) "
                        + "ORDER BY b.urgent DESC, b.slot_start, b.id LIMIT 200")
                .param("p", partnerId).param("s", status).query(BookingRepository::bookingRow).list();
        var cancelledBy = cancelledByOf(rows.stream().map(Row::view).map(BookingView::id).toList());
        return rows.stream().map(r -> partnerView(r, cancelledBy.get(r.view().id()))).toList();
    }

    /** Company profile of one partner: partner columns win, the ACTIVE application backfills the rest. */
    Optional<PartnerProfileView> partnerProfile(UUID partnerId) {
        return jdbc.sql("""
                        SELECT coalesce(p.trade_name, a.trade_name), a.official_name, coalesce(p.city, a.city), a.sector,
                               coalesce(p.description, a.description), coalesce(p.address, a.address),
                               coalesce(p.phone, a.phone), coalesce(p.whatsapp, a.whatsapp)
                        FROM partner p
                        LEFT JOIN business_application a ON a.partner_id = p.id AND a.status = 'ACTIVE'
                        WHERE p.id = :p""")
                .param("p", partnerId)
                .query((rs, n) -> new PartnerProfileView(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), rs.getString(8), "ACTIVE")).optional();
    }

    boolean cityActive(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :s AND active)").param("s", slug).query(Boolean.class).single();
    }

    /** Updates the partner profile columns and, when the partner came through onboarding, mirrors them onto the ACTIVE application. */
    void updatePartnerProfile(UUID partnerId, PartnerProfileInput body) {
        jdbc.sql("""
                        UPDATE partner SET trade_name = :tn, description = :d, city = :c, address = :a, phone = :ph, whatsapp = :wa
                        WHERE id = :p""")
                .param("tn", body.tradeName().strip()).param("d", body.description().strip()).param("c", body.city())
                .param("a", body.address().strip()).param("ph", body.phone()).param("wa", body.whatsapp())
                .param("p", partnerId).update();
        jdbc.sql("""
                        UPDATE business_application SET trade_name = :tn, description = :d, city = :c, address = :a, phone = :ph, whatsapp = :wa
                        WHERE partner_id = :p AND status = 'ACTIVE'""")
                .param("tn", body.tradeName().strip()).param("d", body.description().strip()).param("c", body.city())
                .param("a", body.address().strip()).param("ph", body.phone()).param("wa", body.whatsapp())
                .param("p", partnerId).update();
    }

    /** Order counters of one offer of [partnerId]; empty when the offer is not theirs. */
    Optional<ServiceStatsView> serviceStats(UUID partnerId, UUID offerId) {
        boolean own = jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :o AND partner_id = :p)")
                .param("o", offerId).param("p", partnerId).query(Boolean.class).single();
        if (!own) return Optional.empty();
        return jdbc.sql("""
                        SELECT count(*),
                               count(*) FILTER (WHERE status = 'completed'),
                               count(*) FILTER (WHERE status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')),
                               count(*) FILTER (WHERE status = 'cancelled'),
                               count(*) FILTER (WHERE status = 'declined')
                        FROM booking_request WHERE offer_id = :o""")
                .param("o", offerId)
                .query((rs, n) -> new ServiceStatsView(offerId, rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5)))
                .optional();
    }

    Optional<PartnerBookingView> partnerBooking(UUID partnerId, UUID id) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.partner_id = :p AND b.id = :id")
                .param("p", partnerId).param("id", id).query(BookingRepository::bookingRow).optional()
                .map(r -> partnerView(r, cancelledByOf(java.util.List.of(id)).get(id)));
    }

    /** Partner-visible history: action, from/to status and actor role. Subjects and event details never leave the service. */
    List<PartnerEventView> partnerTimeline(UUID booking) {
        return jdbc.sql("SELECT action, from_status, to_status, actor_role, created_at FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new PartnerEventView(rs.getString(1), rs.getString(2), rs.getString(3),
                        rs.getString(4), iso(rs.getObject(5, OffsetDateTime.class)))).list();
    }

    /** All disputes of the partner's bookings (newest first); {@code status} narrows the list when given. */
    List<PartnerDisputeView> partnerDisputesAll(UUID partnerId, String status) {
        return jdbc.sql("""
                        SELECT d.id, d.booking_id, b.order_number, o.title, b.slot_start, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at
                        FROM dispute d
                        JOIN booking_request b ON b.id = d.booking_id
                        JOIN service_offer o ON o.id = b.offer_id
                        WHERE b.partner_id = :p AND (CAST(:s AS text) IS NULL OR d.status = :s)
                        ORDER BY d.created_at DESC, d.id LIMIT 200""")
                .param("p", partnerId).param("s", status)
                .query((rs, n) -> new PartnerDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)),
                        rs.getObject(11, OffsetDateTime.class) == null ? null : iso(rs.getObject(11, OffsetDateTime.class)))).list();
    }

    // ---- lifecycle ---------------------------------------------------------------------------------------------

    /** Who may touch a row: every non-null field narrows the WHERE clause, so a scope can never be skipped by omission. */
    record Scope(UUID partnerId, String consumer, UUID specialistId) {
        static Scope ofPartner(UUID p) { return new Scope(p, null, null); }
        static Scope ofConsumer(String c) { return new Scope(null, c, null); }
        static Scope ofSpecialist(UUID s) { return new Scope(null, null, s); }
    }

    private static final String SCOPE_SQL = " AND (CAST(:sp AS uuid) IS NULL OR partner_id = :sp) "
            + "AND (CAST(:sc AS text) IS NULL OR consumer_subject = :sc) AND (CAST(:ss AS uuid) IS NULL OR specialist_id = :ss)";

    Optional<String> statusOf(Scope scope, UUID id) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :id" + SCOPE_SQL)
                .param("id", id).param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId())
                .query(String.class).optional();
    }

    /**
     * Compare-and-set transition: succeeds only when the row is in one of {@code from}. Concurrent callers race on this single
     * UPDATE, exactly one wins; the version is bumped so clients can detect that the row changed.
     * @param specialist {@code keep} leaves the assignment, {@code CLEAR} removes it, anything else assigns.
     */
    static final UUID KEEP = new UUID(0, 0), CLEAR = new UUID(0, 1);

    boolean transition(Scope scope, UUID id, Collection<String> from, String to, UUID specialist) {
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

    boolean reschedule(Scope scope, UUID id, Collection<String> from, String to, Instant slot) {
        return jdbc.sql("""
                UPDATE booking_request SET slot_start = :slot, status = :to, version = version + 1, updated_at = current_timestamp
                WHERE id = :id AND status IN (:from)""" + SCOPE_SQL)
                .param("slot", slot.atOffset(java.time.ZoneOffset.UTC)).param("to", to).param("id", id).param("from", from)
                .param("sp", scope.partnerId()).param("sc", scope.consumer()).param("ss", scope.specialistId()).update() == 1;
    }

    Optional<String> specialistName(UUID specialist) {
        return jdbc.sql("SELECT name FROM specialist WHERE id = :id").param("id", specialist).query(String.class).optional();
    }

    Optional<UUID> offerIdOf(UUID bookingId) {
        return jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :id").param("id", bookingId).query(UUID.class).optional();
    }

    void addEvent(UUID booking, String role, String subject, String action, String from, String to, String detail) {
        jdbc.sql("""
                INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status, detail)
                VALUES (:b, :r, :s, :a, :f, :t, :d)""")
                .param("b", booking).param("r", role).param("s", subject).param("a", action).param("f", from).param("t", to)
                .param("d", detail).update();
    }

    List<TimelineEntry> timeline(UUID booking) {
        return jdbc.sql("SELECT action, to_status, created_at FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new TimelineEntry(rs.getString(1), rs.getString(2),
                        iso(rs.getObject(3, OffsetDateTime.class)))).list();
    }

    /** Control's view of all orders, newest first; {@code status} narrows the list when given. */
    List<ControlOrderView> controlOrders(String status, UUID specialistId, int limit) {
        return orderHistory(status, specialistId, null, "", 0, limit);
    }

    List<ControlOrderView> orderHistory(String status, UUID specialistId, UUID partnerId, String query, int offset, int limit) {
        return jdbc.sql("""
                SELECT b.id, b.status, o.title, p.name, sp.name, b.slot_start, b.street, b.apartment, b.created_at, b.latitude, b.longitude,
                       b.order_number, b.price_type, b.price_from, b.currency, b.slot_minutes, b.specialist_id,
                       (SELECT pi.id FROM payment_intent pi WHERE pi.order_id = b.id ORDER BY pi.created_at DESC LIMIT 1),
                       o.city, o.category_id
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id JOIN partner p ON p.id = b.partner_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                WHERE (CAST(:st AS text) IS NULL OR b.status = :st)
                  AND (CAST(:specialist AS uuid) IS NULL OR b.specialist_id = :specialist)
                  AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = :partner)
                  AND (:query = '' OR strpos(lower(concat_ws(' ', b.order_number, o.title, b.street, b.apartment, sp.name)), lower(:query)) > 0)
                ORDER BY b.created_at DESC, b.id LIMIT :n OFFSET :offset""")
                .param("partner", partnerId).param("query", query).param("offset", offset)
                .param("st", status).param("specialist", specialistId).param("n", limit)
                .query((rs, n) -> new ControlOrderView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), iso(rs.getObject(6, OffsetDateTime.class)), rs.getString(7), rs.getString(8),
                        iso(rs.getObject(9, OffsetDateTime.class)), rs.getObject(10, Double.class), rs.getObject(11, Double.class),
                        rs.getString(12), rs.getString(13), rs.getObject(14, Integer.class), rs.getString(15),
                        rs.getObject(16, Integer.class), rs.getObject(17, UUID.class),
                        rs.getObject(18, UUID.class), rs.getString(19), rs.getObject(20, UUID.class))).list();
    }

    List<AuditEntry> audit(UUID booking) {
        return jdbc.sql("SELECT id, action, actor_role, actor_subject, from_status, to_status, detail, created_at "
                        + "FROM booking_event WHERE booking_id = :b ORDER BY id")
                .param("b", booking).query((rs, n) -> new AuditEntry(rs.getLong(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getString(7), iso(rs.getObject(8, OffsetDateTime.class)))).list();
    }

    boolean bookingExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :id").param("id", id).query(Integer.class).single() > 0;
    }

    // ---- specialists -------------------------------------------------------------------------------------------

    List<PartnerView> partners() {
        return jdbc.sql("SELECT id, name FROM partner ORDER BY lower(name), id")
                .query((rs, n) -> new PartnerView(rs.getObject("id", UUID.class), rs.getString("name"))).list();
    }

    /** Control's companies list: profile facts plus activity counters, newest tenants first. */
    List<ControlPartnerView> controlPartners() {
        return jdbc.sql("""
                SELECT p.id, p.name, p.trade_name, p.city, p.phone, p.created_at,
                       (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id),
                       (SELECT count(*) FROM booking_request b WHERE b.partner_id = p.id),
                       (SELECT count(*) FROM specialist s WHERE s.partner_id = p.id)
                FROM partner p ORDER BY p.created_at DESC, p.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlPartnerView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getString(4), rs.getString(5), iso(rs.getObject(6, OffsetDateTime.class)),
                        rs.getLong(7), rs.getLong(8), rs.getLong(9))).list();
    }

    Optional<SpecialistView> linkSpecialist(UUID partnerId, UUID id, String subject) {
        return jdbc.sql("""
                UPDATE specialist SET subject = :s
                WHERE id = :id AND partner_id = :p AND subject IS NULL
                RETURNING id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en, experience_years, invite_expires_at, verified, restricted
                """).param("id", id).param("p", partnerId).param("s", subject)
                .query(BookingRepository::specialistRow).optional();
    }

    Optional<SpecialistView> specialistLinkedTo(UUID partnerId, UUID id, String subject) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE id = :id AND partner_id = :p AND subject = :s")
                .param("id", id).param("p", partnerId).param("s", subject)
                .query(BookingRepository::specialistRow).optional();
    }

    boolean partnerExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM partner WHERE id = :id").param("id", id).query(Integer.class).single() > 0;
    }

    UUID createSpecialist(UUID partnerId, String name, String subject) {
        return createSpecialist(partnerId, name, subject, null, null, null, null, null);
    }

    UUID createSpecialist(UUID partnerId, String name, String subject, String phone,
                          String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO specialist(id, partner_id, subject, name, phone, specialty_ru, specialty_kk, specialty_en, experience_years)"
                        + " VALUES (:id, :p, :s, :n, :ph, :sr, :sk, :se, :ex)")
                .param("id", id).param("p", partnerId).param("s", subject).param("n", name)
                .param("ph", phone).param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears).update();
        return id;
    }

    private static final String SPECIALIST_COLUMNS =
            "id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en, experience_years, invite_expires_at, verified, restricted";

    private static SpecialistView specialistRow(ResultSet rs, int n) throws SQLException {
        var expires = rs.getObject("invite_expires_at", java.time.OffsetDateTime.class);
        boolean linked = rs.getString("subject") != null;
        String inviteStatus = linked || expires == null ? null : (expires.toInstant().isAfter(Instant.now()) ? "pending" : "expired");
        return new SpecialistView(rs.getObject("id", UUID.class), rs.getString("name"), linked,
                rs.getBoolean("active"), rs.getBoolean("available"), rs.getString("phone"),
                rs.getString("specialty_ru"), rs.getString("specialty_kk"), rs.getString("specialty_en"),
                (Integer) rs.getObject("experience_years"), inviteStatus, rs.getBoolean("verified"), rs.getBoolean("restricted"));
    }

    /** Creates an invited specialist: unlinked, off shift until the invite is accepted (B13). */
    UUID createInvitedSpecialist(UUID partnerId, String name, String phone,
                                 String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears,
                                 Instant inviteExpiresAt, Instant inviteDeliveredAt, String inviteProvider) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO specialist(id, partner_id, subject, name, phone, specialty_ru, specialty_kk, specialty_en,
                                               experience_years, available, invite_expires_at, invite_delivered_at, invite_provider)
                        VALUES (:id, :p, NULL, :n, :ph, :sr, :sk, :se, :ex, false, :exp, :del, :pr)""")
                .param("id", id).param("p", partnerId).param("n", name).param("ph", phone)
                .param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears)
                .param("exp", inviteExpiresAt.atOffset(java.time.ZoneOffset.UTC))
                .param("del", inviteDeliveredAt.atOffset(java.time.ZoneOffset.UTC)).param("pr", inviteProvider).update();
        return id;
    }

    Optional<SpecialistView> specialistWithPhone(UUID partnerId, String phone) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE partner_id = :p AND phone = :ph")
                .param("p", partnerId).param("ph", phone).query(BookingRepository::specialistRow).optional();
    }

    /** Outstanding invites for a verified phone (B13 accept path), oldest first. */
    List<SpecialistView> pendingInvitesForPhone(String phone, Instant now) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE phone = :ph AND subject IS NULL AND active "
                        + "AND invite_expires_at IS NOT NULL AND invite_expires_at > :now ORDER BY invite_expires_at, id")
                .param("ph", phone).param("now", now.atOffset(java.time.ZoneOffset.UTC))
                .query(BookingRepository::specialistRow).list();
    }

    /** CAS link on invite acceptance: fills the subject, puts the master on shift, clears the invite. */
    Optional<SpecialistView> linkInvitedSpecialist(UUID id, String subject) {
        return jdbc.sql("""
                        UPDATE specialist SET subject = :s, available = true,
                          invite_expires_at = NULL, invite_delivered_at = NULL, invite_provider = NULL
                        WHERE id = :id AND subject IS NULL
                        RETURNING id, name, subject, active, available, phone, specialty_ru, specialty_kk, specialty_en,
                                  experience_years, invite_expires_at, verified, restricted""")
                .param("id", id).param("s", subject).query(BookingRepository::specialistRow).optional();
    }

    /** Refreshes an outstanding invite (resend): new expiry + delivery stamp, still unlinked only. */
    boolean refreshInvite(UUID id, Instant expiresAt, Instant deliveredAt, String provider) {
        return jdbc.sql("""
                        UPDATE specialist SET invite_expires_at = :exp, invite_delivered_at = :del, invite_provider = :pr
                        WHERE id = :id AND subject IS NULL""")
                .param("id", id).param("exp", expiresAt.atOffset(java.time.ZoneOffset.UTC))
                .param("del", deliveredAt.atOffset(java.time.ZoneOffset.UTC)).param("pr", provider).update() == 1;
    }

    List<SpecialistView> specialistsOf(UUID partnerId) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE partner_id = :p ORDER BY created_at, id")
                .param("p", partnerId).query(BookingRepository::specialistRow).list();
    }

    boolean activeSpecialistOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT count(*) FROM specialist WHERE id = :id AND partner_id = :p AND active AND available")
                .param("id", id).param("p", partnerId).query(Integer.class).single() > 0;
    }

    /** Updates a specialist of this partner; a null optional field leaves the stored value unchanged. False when not theirs. */
    boolean updateSpecialist(UUID partnerId, UUID id, String name, boolean active, boolean available,
                             String phone, String specialtyRu, String specialtyKk, String specialtyEn, Integer experienceYears) {
        return jdbc.sql("""
                        UPDATE specialist SET name = :n, active = :a, available = :v,
                          phone = coalesce(:ph, phone), specialty_ru = coalesce(:sr, specialty_ru),
                          specialty_kk = coalesce(:sk, specialty_kk), specialty_en = coalesce(:se, specialty_en),
                          experience_years = coalesce(:ex, experience_years)
                        WHERE id = :id AND partner_id = :p""")
                .param("n", name).param("a", active).param("v", available)
                .param("ph", phone).param("sr", specialtyRu).param("sk", specialtyKk).param("se", specialtyEn).param("ex", experienceYears)
                .param("id", id).param("p", partnerId).update() == 1;
    }

    Optional<SpecialistView> specialistOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE id = :id AND partner_id = :p")
                .param("id", id).param("p", partnerId).query(BookingRepository::specialistRow).optional();
    }

    /** Jobs of the specialist that are still on the books (assigned .. in progress). */
    int liveJobsOf(UUID specialistId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status IN ('assigned','accepted','en_route','arrived','in_progress')")
                .param("s", specialistId).query(Integer.class).single();
    }

    // ---- partner schedule ----------------------------------------------------------------------------------------

    List<ScheduleDay> schedule(UUID partnerId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :p ORDER BY weekday")
                .param("p", partnerId).query((rs, n) -> new ScheduleDay((int) rs.getShort(1), rs.getObject(2, LocalTime.class).toString().substring(0, 5),
                        rs.getObject(3, LocalTime.class).toString().substring(0, 5))).list();
    }

    List<ScheduleDay> specialistSchedule(UUID specialistId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM specialist_schedule WHERE specialist_id = :s ORDER BY weekday")
                .param("s", specialistId)
                .query((rs, n) -> new ScheduleDay((int) rs.getShort(1), rs.getObject(2, LocalTime.class).toString().substring(0, 5),
                        rs.getObject(3, LocalTime.class).toString().substring(0, 5))).list();
    }

    void replaceSpecialistSchedule(UUID specialistId, List<ScheduleDay> days) {
        jdbc.sql("DELETE FROM specialist_schedule WHERE specialist_id = :s").param("s", specialistId).update();
        for (ScheduleDay d : days) {
            jdbc.sql("INSERT INTO specialist_schedule(specialist_id, weekday, start_time, end_time) VALUES (:s, :w, :st, :en)")
                    .param("s", specialistId).param("w", d.weekday().shortValue())
                    .param("st", LocalTime.parse(d.start())).param("en", LocalTime.parse(d.end())).update();
        }
    }

    /**
     * Whether [slotStart] (+[slotMinutes]) fits the specialist's own weekly hours in Almaty wall-clock time.
     * No schedule rows means no personal restriction. The slot must lie fully inside the weekday window.
     */
    boolean specialistWithinSchedule(UUID specialistId, java.time.OffsetDateTime slotStart, int slotMinutes) {
        var local = slotStart.atZoneSameInstant(ZONE);
        int weekday = local.getDayOfWeek().getValue();
        java.time.LocalTime from = local.toLocalTime();
        java.time.LocalTime to = from.plusMinutes(slotMinutes);
        Boolean hasRows = jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist_schedule WHERE specialist_id = :s)")
                .param("s", specialistId).query(Boolean.class).single();
        if (!hasRows) return true;
        return jdbc.sql("""
                        SELECT EXISTS (SELECT 1 FROM specialist_schedule
                        WHERE specialist_id = :s AND weekday = :w AND start_time <= :from AND :to <= end_time)""")
                .param("s", specialistId).param("w", weekday).param("from", from).param("to", to).query(Boolean.class).single();
    }

    /**
     * Whether at least one specialist of the partner can actually take a job at [slotStart]:
     * active, on shift, personal weekly hours covering the whole slot (no rows = unrestricted),
     * and no overlapping live job already assigned to them. [excludeBooking] frees the rescheduling
     * booking's own specialist. This is availability, not a reservation: unassigned pending
     * requests deliberately do not block a specialist for other offers.
     */
    boolean slotHasAvailableSpecialist(UUID partnerId, Instant slotStart, int slotMinutes, UUID excludeBooking) {
        var start = slotStart.atOffset(java.time.ZoneOffset.UTC);
        var end = slotStart.plusSeconds(slotMinutes * 60L).atOffset(java.time.ZoneOffset.UTC);
        return jdbc.sql("""
                        SELECT EXISTS (
                          SELECT 1 FROM specialist s
                          WHERE s.partner_id = :p AND s.active AND s.available
                          AND (NOT EXISTS (SELECT 1 FROM specialist_schedule ss0 WHERE ss0.specialist_id = s.id)
                               OR EXISTS (SELECT 1 FROM specialist_schedule ss
                                          WHERE ss.specialist_id = s.id
                                            AND ss.weekday = CAST(EXTRACT(ISODOW FROM (:start AT TIME ZONE 'Asia/Almaty')) AS smallint)
                                            AND ss.start_time <= CAST(:start AT TIME ZONE 'Asia/Almaty' AS time)
                                            AND CAST(:start AT TIME ZONE 'Asia/Almaty' AS time) + (:mins || ' minutes')::interval <= ss.end_time))
                          AND NOT EXISTS (SELECT 1 FROM booking_request b2
                                          WHERE b2.specialist_id = s.id AND b2.id <> :x
                                            AND b2.status IN ('assigned','accepted','en_route','arrived','in_progress')
                                            AND b2.slot_start < :end
                                            AND :start < b2.slot_start + (b2.slot_minutes || ' minutes')::interval))""")
                .param("p", partnerId).param("start", start).param("end", end).param("mins", slotMinutes)
                .param("x", excludeBooking == null ? new UUID(0, 0) : excludeBooking)
                .query(Boolean.class).single();
    }

    /** Stores the structured cancellation category on the row (B5); the free text never lands here. */
    void setCancelReasonCategory(UUID bookingId, String category) {
        jdbc.sql("UPDATE booking_request SET cancel_reason_category = :c WHERE id = :id")
                .param("c", category).param("id", bookingId).update();
    }

    /** Pending requests past their decision deadline, oldest first; [partnerId]/[consumer] narrow the sweep. */
    List<UUID> duePendingIds(Instant now, UUID partnerId, String consumer, int limit) {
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
    boolean expirePending(UUID id, Instant now) {
        return jdbc.sql("""
                        UPDATE booking_request SET status = 'declined', version = version + 1, updated_at = current_timestamp
                        WHERE id = :id AND status = 'pending' AND decision_deadline_at IS NOT NULL AND decision_deadline_at <= :now""")
                .param("id", id).param("now", now.atOffset(java.time.ZoneOffset.UTC)).update() == 1;
    }

    // ---- B2 call sessions ----------------------------------------------------------------------------------------

    record CallSessionRow(UUID id, UUID bookingId, String status, String provider, OffsetDateTime expiresAt) {}

    /** The newest still-valid call session for this partner+booking, if any (reused instead of spamming new ones). */
    Optional<CallSessionRow> activeCallSession(UUID partnerId, UUID bookingId, Instant now) {
        return jdbc.sql("""
                        SELECT id, booking_id, status, provider, expires_at FROM booking_call_session
                        WHERE partner_id = :p AND booking_id = :b AND expires_at > :now
                        ORDER BY created_at DESC, id DESC LIMIT 1""")
                .param("p", partnerId).param("b", bookingId).param("now", now.atOffset(java.time.ZoneOffset.UTC))
                .query((rs, n) -> new CallSessionRow(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getObject(5, OffsetDateTime.class))).optional();
    }

    UUID insertCallSession(UUID bookingId, UUID partnerId, String initiatedBy, String provider, Instant expiresAt) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO booking_call_session(id, booking_id, partner_id, initiated_by, provider, status, expires_at)
                        VALUES (:id, :b, :p, :by, :pr, 'requested', :exp)""")
                .param("id", id).param("b", bookingId).param("p", partnerId).param("by", initiatedBy)
                .param("pr", provider).param("exp", expiresAt.atOffset(java.time.ZoneOffset.UTC)).update();
        return id;
    }

    void replaceSchedule(UUID partnerId, List<ScheduleDay> days) {
        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = :p").param("p", partnerId).update();
        for (ScheduleDay d : days) {
            jdbc.sql("INSERT INTO partner_schedule(partner_id, weekday, start_time, end_time) VALUES (:p, :w, :s, :e)")
                    .param("p", partnerId).param("w", d.weekday().shortValue()).param("s", LocalTime.parse(d.start())).param("e", LocalTime.parse(d.end())).update();
        }
    }

    Optional<UUID> specialistOfSubject(String subject) {
        return jdbc.sql("SELECT id FROM specialist WHERE subject = :s AND active").param("s", subject).query(UUID.class).optional();
    }

    /** The specialist row linked to a subject, active or not: the service distinguishes unlinked from deactivated. */
    Optional<SpecialistView> specialistViewOfSubject(String subject) {
        return jdbc.sql("SELECT " + SPECIALIST_COLUMNS + " FROM specialist WHERE subject = :s")
                .param("s", subject).query((rs, n) -> new SpecialistView(rs.getObject("id", UUID.class), rs.getString("name"), true,
                        rs.getBoolean("active"), rs.getBoolean("available"), rs.getString("phone"),
                        rs.getString("specialty_ru"), rs.getString("specialty_kk"), rs.getString("specialty_en"),
                        (Integer) rs.getObject("experience_years"), null, rs.getBoolean("verified"), rs.getBoolean("restricted"))).optional();
    }

    String partnerNameOfSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT p.name FROM specialist s JOIN partner p ON p.id = s.partner_id WHERE s.id = :s")
                .param("s", specialistId).query(String.class).single();
    }

    void setSpecialistAvailable(UUID specialistId, boolean available) {
        jdbc.sql("UPDATE specialist SET available = :a WHERE id = :s AND active").param("a", available).param("s", specialistId).update();
    }

    /** (published average rating or null, published count, total review count) over the specialist's jobs. */
    record RatingStats(BigDecimal publishedAvg, int publishedReviews, int totalReviews) {}

    RatingStats ratingStatsOf(UUID specialistId) {
        return jdbc.sql("""
                SELECT avg(r.rating) FILTER (WHERE r.published), count(*) FILTER (WHERE r.published), count(*)
                FROM review r JOIN booking_request b ON b.id = r.booking_id WHERE b.specialist_id = :s""")
                .param("s", specialistId)
                .query((rs, n) -> new RatingStats(rs.getObject(1, BigDecimal.class), rs.getInt(2), rs.getInt(3))).single();
    }

    TeamStatsView teamStats(UUID partner, java.time.LocalDate start, java.time.LocalDate endExclusive) {
        OffsetDateTime from = start.atStartOfDay(ZONE).toOffsetDateTime();
        OffsetDateTime to = endExclusive.atStartOfDay(ZONE).toOffsetDateTime();
        record Member(TeamEmployee employee, boolean active, boolean busy, long points) {}
        // A review has no publication timestamp. Use creation time and current publication status.
        List<Member> members = jdbc.sql("""
                SELECT s.id, s.active,
                       bool_or(b.status IN ('assigned','accepted','en_route','arrived','in_progress')) AS busy,
                       count(b.id) FILTER (WHERE b.status = 'completed' AND b.slot_start >= :lo AND b.slot_start < :hi),
                       round(avg(r.rating), 1), count(r.id), coalesce(sum(r.rating), 0)
                FROM specialist s
                LEFT JOIN booking_request b ON b.specialist_id = s.id AND b.partner_id = s.partner_id
                LEFT JOIN review r ON r.booking_id = b.id AND b.status = 'completed' AND r.published
                                  AND r.created_at >= :lo AND r.created_at < :hi
                WHERE s.partner_id = :p
                GROUP BY s.id ORDER BY s.id
                """).param("p", partner).param("lo", from).param("hi", to)
                .query((rs, n) -> new Member(new TeamEmployee(rs.getObject(1, UUID.class), rs.getLong(4),
                        rs.getBigDecimal(5), rs.getLong(6)), rs.getBoolean(2), rs.getBoolean(3), rs.getLong(7))).list();
        record Day(java.time.LocalDate date, long count) {}
        List<Day> days = jdbc.sql("""
                SELECT (slot_start AT TIME ZONE 'Asia/Almaty')::date, count(*)
                FROM booking_request WHERE partner_id = :p AND status = 'completed'
                  AND slot_start >= :lo AND slot_start < :hi GROUP BY 1
                """).param("p", partner).param("lo", from).param("hi", to)
                .query((rs, n) -> new Day(rs.getObject(1, java.time.LocalDate.class), rs.getLong(2))).list();
        List<Long> counts = new java.util.ArrayList<>(java.util.Collections.nCopies(
                (int) (endExclusive.toEpochDay() - start.toEpochDay()), 0L));
        for (Day day : days) counts.set((int) (day.date().toEpochDay() - start.toEpochDay()), day.count());
        long revenue = jdbc.sql("""
                SELECT coalesce(sum(CASE kind WHEN 'partner_payable' THEN amount_tenge
                                              WHEN 'partner_clawback' THEN -amount_tenge END), 0)
                FROM payment_settlement WHERE partner_id = :p AND created_at >= :lo AND created_at < :hi
                """).param("p", partner).param("lo", from).param("hi", to).query(Long.class).single();
        int active = 0, busy = 0;
        long points = 0, published = 0;
        for (Member member : members) {
            if (member.active()) {
                active++;
                if (member.busy()) busy++;
            }
            points += member.points();
            published += member.employee().published();
        }
        BigDecimal rating = published == 0 ? null : BigDecimal.valueOf(points)
                .divide(BigDecimal.valueOf(published), 1, java.math.RoundingMode.HALF_UP);
        return new TeamStatsView(active, counts.stream().mapToLong(Long::longValue).sum(), revenue, rating,
                counts, members.stream().map(Member::employee).toList(), busy, active - busy, members.size() - active);
    }

    /**
     * Aggregates of one specialist of [partnerId]; empty when the specialist is not theirs.
     * Published-rating semantics mirror the public aggregates: Control-published reviews on completed jobs.
     */
    Optional<SpecialistStatsView> specialistStats(UUID partnerId, UUID specialistId) {
        boolean own = jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :s AND partner_id = :p)")
                .param("s", specialistId).param("p", partnerId).query(Boolean.class).single();
        if (!own) return Optional.empty();
        return jdbc.sql("""
                        SELECT
                          (SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status = 'completed'),
                          (SELECT count(*) FROM booking_request WHERE specialist_id = :s
                             AND status IN ('assigned','accepted','en_route','arrived','in_progress')),
                          (SELECT count(*) FROM review r JOIN booking_request b ON b.id = r.booking_id
                             WHERE b.specialist_id = :s AND b.status = 'completed' AND r.published),
                          (SELECT round(avg(r.rating), 1) FROM review r JOIN booking_request b ON b.id = r.booking_id
                             WHERE b.specialist_id = :s AND b.status = 'completed' AND r.published)""")
                .param("s", specialistId)
                .query((rs, n) -> new SpecialistStatsView(specialistId, rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getObject(4, java.math.BigDecimal.class)))
                .optional();
    }

    int completedJobsOf(UUID specialistId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status = 'completed'")
                .param("s", specialistId).query(Integer.class).single();
    }

    List<ProJobView> proJobs(UUID specialistId) {
        return jdbc.sql(BOOKING_SELECT + " WHERE b.specialist_id = :s AND b.status IN "
                        + "('assigned','accepted','en_route','arrived','in_progress','completed','cancelled') ORDER BY b.slot_start, b.id LIMIT 200")
                .param("s", specialistId).query(BookingRepository::bookingRow).list().stream().map(BookingRepository::proView).toList();
    }

    Optional<ProJobView> proJob(UUID specialistId, UUID id) {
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

    /** The partner that employs the specialist (for read-only schedule lookups). */
    UUID partnerOfSpecialist(UUID specialistId) {
        return jdbc.sql("SELECT partner_id FROM specialist WHERE id = :s").param("s", specialistId).query(UUID.class).single();
    }

    // ---- estimates and extra work -------------------------------------------------------------------------------

    /** Row lock on the booking: proposing an estimate and completing the job serialize on it, so a job never completes with an open estimate. */
    void lockBooking(UUID id) {
        jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id FOR UPDATE").param("id", id).query(Integer.class).optional();
    }

    /** Throws DuplicateKeyException when the booking already has an open estimate. */
    void insertEstimate(UUID id, UUID booking, String kind, String title, int amount, String note, UUID specialist) {
        jdbc.sql("""
                INSERT INTO estimate(id, booking_id, kind, title, amount_tenge, note, proposed_by)
                VALUES (:id, :b, :k, :t, :a, :n, :s)""")
                .param("id", id).param("b", booking).param("k", kind).param("t", title).param("a", amount).param("n", note)
                .param("s", specialist).update();
    }

    boolean hasOpenEstimate(UUID booking) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM estimate WHERE booking_id = :b AND status = 'proposed')")
                .param("b", booking).query(Boolean.class).single();
    }

    List<EstimateView> estimates(UUID booking) {
        var rows = jdbc.sql("""
                SELECT id, booking_id, kind, title, amount_tenge, note, status, created_at, decided_at
                FROM estimate WHERE booking_id = :b ORDER BY created_at, id""")
                .param("b", booking).query((rs, n) -> new EstimateView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getInt(5), rs.getString(6), rs.getString(7),
                        iso(rs.getObject(8, OffsetDateTime.class)),
                        rs.getObject(9, OffsetDateTime.class) == null ? null : iso(rs.getObject(9, OffsetDateTime.class)), List.of())).list();
        if (rows.isEmpty()) return rows;
        var lines = jdbc.sql("""
                SELECT id, estimate_id, kind, title, qty, unit, unit_price_tenge, line_total_tenge, position
                FROM estimate_line WHERE estimate_id IN (:ids) ORDER BY estimate_id, position""")
                .param("ids", rows.stream().map(EstimateView::id).toList())
                .query((rs, n) -> java.util.Map.entry(rs.getObject(2, UUID.class), new EstimateLineView(rs.getObject(1, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getInt(5), rs.getString(6), rs.getInt(7), rs.getInt(8), rs.getInt(9)))).list();
        java.util.Map<UUID, List<EstimateLineView>> byEstimate = new java.util.LinkedHashMap<>();
        for (var e : lines) byEstimate.computeIfAbsent(e.getKey(), k -> new java.util.ArrayList<>()).add(e.getValue());
        return rows.stream().map(e -> new EstimateView(e.id(), e.bookingId(), e.kind(), e.title(), e.amountTenge(), e.note(), e.status(),
                e.createdAt(), e.decidedAt(), byEstimate.getOrDefault(e.id(), List.of()))).toList();
    }

    /** Inserts the priced positions of a freshly proposed estimate, in request order. */
    void insertEstimateLines(UUID estimateId, List<EstimateLineInput> lines) {
        int position = 1;
        for (var l : lines) {
            String unit = l.unit() == null || l.unit().strip().isEmpty() ? "шт" : l.unit().strip();
            jdbc.sql("""
                    INSERT INTO estimate_line(id, estimate_id, position, kind, title, qty, unit, unit_price_tenge, line_total_tenge)
                    VALUES (:id, :e, :p, :k, :t, :q, :u, :price, :total)""")
                    .param("id", UUID.randomUUID()).param("e", estimateId).param("p", position++)
                    .param("k", l.kind()).param("t", l.title().strip()).param("q", l.qty()).param("u", unit)
                    .param("price", l.unitPriceTenge()).param("total", l.qty() * l.unitPriceTenge()).update();
        }
    }

    boolean estimateOpen(UUID booking, UUID estimate) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM estimate WHERE id = :e AND booking_id = :b)").param("e", estimate).param("b", booking)
                .query(Boolean.class).single();
    }

    /** Consumer decision: only the owner of the booking, only while proposed. */
    boolean decideEstimate(String consumer, UUID booking, UUID estimate, String to) {
        return jdbc.sql("""
                UPDATE estimate SET status = :to, decided_at = current_timestamp
                WHERE id = :e AND booking_id = :b AND status = 'proposed'
                  AND EXISTS (SELECT 1 FROM booking_request r WHERE r.id = :b AND r.consumer_subject = :c)""")
                .param("to", to).param("e", estimate).param("b", booking).param("c", consumer).update() == 1;
    }

    /** Only the proposing specialist can withdraw, only while proposed. */
    boolean withdrawEstimate(UUID specialist, UUID booking, UUID estimate) {
        return jdbc.sql("""
                UPDATE estimate SET status = 'withdrawn', decided_at = current_timestamp
                WHERE id = :e AND booking_id = :b AND status = 'proposed' AND proposed_by = :s""")
                .param("e", estimate).param("b", booking).param("s", specialist).update() == 1;
    }

    // ---- photo evidence metadata ----------------------------------------------------------------------------------

    int photoCount(UUID booking) {
        return jdbc.sql("SELECT count(*) FROM booking_photo WHERE booking_id = :b AND (status = 'uploaded' OR created_at > current_timestamp - interval '24 hours')").param("b", booking).query(Integer.class).single();
    }

    void insertPhoto(UUID id, UUID booking, String kind, String contentType, int size, String key, UUID specialist) {
        jdbc.sql("""
                INSERT INTO booking_photo(id, booking_id, kind, content_type, size_bytes, storage_key, uploaded_by)
                VALUES (:id, :b, :k, :c, :s, :key, :sp)""")
                .param("id", id).param("b", booking).param("k", kind).param("c", contentType).param("s", size).param("key", key)
                .param("sp", specialist).update();
    }

    private static final String PHOTO_SELECT = "SELECT id, booking_id, kind, content_type, size_bytes, status, created_at FROM booking_photo ";

    private static PhotoView photoRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new PhotoView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getInt(5),
                rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)));
    }

    List<PhotoView> photos(UUID booking, boolean uploadedOnly) {
        return jdbc.sql(PHOTO_SELECT + "WHERE booking_id = :b" + (uploadedOnly ? " AND status = 'uploaded'" : " AND (status = 'uploaded' OR created_at > current_timestamp - interval '24 hours')") + " ORDER BY created_at, id")
                .param("b", booking).query(BookingRepository::photoRow).list();
    }

    /** The photo and its storage key, only if it belongs to this booking and was requested by this specialist. */
    Optional<String[]> photoKey(UUID booking, UUID photo, UUID specialist) {
        return jdbc.sql("SELECT storage_key, size_bytes, content_type FROM booking_photo WHERE id = :p AND booking_id = :b AND uploaded_by = :s")
                .param("p", photo).param("b", booking).param("s", specialist)
                .query((rs, n) -> new String[]{rs.getString(1), Integer.toString(rs.getInt(2)), rs.getString(3)}).optional();
    }

    /** Storage key of an UPLOADED photo of this booking (ownership of the booking is checked by the caller). */
    Optional<String> uploadedPhotoKey(UUID booking, UUID photo) {
        return jdbc.sql("SELECT storage_key FROM booking_photo WHERE id = :p AND booking_id = :b AND status = 'uploaded'")
                .param("p", photo).param("b", booking).query(String.class).optional();
    }

    /** A reservation that was never confirmed within 24 hours is expired: it no longer counts and cannot be confirmed. */
    boolean photoReservationExpired(UUID photo) {
        return jdbc.sql("SELECT count(*) FROM booking_photo WHERE id = :p AND status = 'requested' AND created_at <= current_timestamp - interval '24 hours'")
                .param("p", photo).query(Integer.class).single() == 1;
    }

    boolean markUploaded(UUID photo) {
        return jdbc.sql("UPDATE booking_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :p AND status = 'requested'")
                .param("p", photo).update() == 1;
    }

    PhotoView photo(UUID id) {
        return jdbc.sql(PHOTO_SELECT + "WHERE id = :id").param("id", id).query(BookingRepository::photoRow).single();
    }

    // ---- reviews and disputes -----------------------------------------------------------------------------------

    /** Throws DuplicateKeyException when the booking already has a review. */
    void insertReview(UUID id, UUID booking, String consumer, int rating, String comment, boolean punctual, boolean quality, boolean tidy) {
        jdbc.sql("""
                INSERT INTO review(id, booking_id, consumer_subject, rating, comment, punctual, quality, tidy)
                VALUES (:id, :b, :c, :r, :m, :p, :q, :t)""")
                .param("id", id).param("b", booking).param("c", consumer).param("r", rating).param("m", comment)
                .param("p", punctual).param("q", quality).param("t", tidy).update();
    }

    /** The review without its photos (the service adds them): they live in their own table and need their own authorisation. */
    Optional<ReviewView> review(UUID booking) {
        return jdbc.sql("SELECT id, booking_id, rating, comment, created_at, punctual, quality, tidy, published FROM review WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new ReviewView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getInt(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), new OrderDtos.ReviewCriteria(rs.getBoolean(6), rs.getBoolean(7), rs.getBoolean(8)),
                        rs.getBoolean(9), List.of())).optional();
    }

    /** Inserts the confirmation; returns false when the booking was already confirmed (idempotent: nothing is overwritten). */
    boolean insertCompletion(UUID booking, String consumer) {
        return jdbc.sql("INSERT INTO completion_confirmation(booking_id, consumer_subject) VALUES (:b, :c) ON CONFLICT (booking_id) DO NOTHING")
                .param("b", booking).param("c", consumer).update() == 1;
    }

    Optional<CompletionView> completion(UUID booking) {
        return jdbc.sql("SELECT booking_id, confirmed_at FROM completion_confirmation WHERE booking_id = :b").param("b", booking)
                .query((rs, n) -> new CompletionView(rs.getObject(1, UUID.class), iso(rs.getObject(2, OffsetDateTime.class)))).optional();
    }

    boolean hasOpenDispute(UUID booking) {
        return jdbc.sql("SELECT count(*) FROM dispute WHERE booking_id = :b AND status = 'open'").param("b", booking).query(Integer.class).single() > 0;
    }

    /** Reviews of the specialist's jobs (newest first). No consumer identity is exposed. */
    List<ProReviewView> proReviews(UUID specialistId) {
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

    /** Disputes on the specialist's jobs (newest first). No consumer identity is exposed. */
    List<ProDisputeView> proDisputesOf(UUID specialistId) {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, b.order_number, o.title, b.slot_start, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at
                FROM dispute d
                JOIN booking_request b ON b.id = d.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                WHERE b.specialist_id = :s ORDER BY d.created_at DESC, d.id LIMIT 200""")
                .param("s", specialistId)
                .query((rs, n) -> new ProDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6), rs.getString(7), rs.getString(8), rs.getString(9),
                        iso(rs.getObject(10, OffsetDateTime.class)),
                        rs.getObject(11, OffsetDateTime.class) == null ? null : iso(rs.getObject(11, OffsetDateTime.class)))).list();
    }

    /** One dispute, only when its booking belongs to the specialist (otherwise indistinguishable from missing). */
    Optional<DisputeView> disputeForSpecialist(UUID specialistId, UUID disputeId) {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at
                FROM dispute d JOIN booking_request b ON b.id = d.booking_id
                WHERE d.id = :id AND b.specialist_id = :s""")
                .param("id", disputeId).param("s", specialistId)
                .query((rs, n) -> new DisputeView(rs.getObject("id", UUID.class), rs.getObject("booking_id", UUID.class), rs.getString("reason"),
                        rs.getString("description"), rs.getString("status"), rs.getString("resolution"),
                        iso(rs.getObject("created_at", OffsetDateTime.class)),
                        rs.getObject("resolved_at", OffsetDateTime.class) == null ? null : iso(rs.getObject("resolved_at", OffsetDateTime.class)))).optional();
    }

    /** Throws DuplicateKeyException when the booking already has an open dispute. */
    void insertDispute(UUID id, UUID booking, String consumer, String reason, String description) {
        jdbc.sql("INSERT INTO dispute(id, booking_id, consumer_subject, reason, description) VALUES (:id, :b, :c, :r, :d)")
                .param("id", id).param("b", booking).param("c", consumer).param("r", reason).param("d", description).update();
    }

    private static final String DISPUTE_SELECT =
            "SELECT id, booking_id, reason, description, status, resolution, created_at, resolved_at FROM dispute ";

    private static DisputeView disputeRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new DisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)), rs.getObject(8, OffsetDateTime.class) == null ? null : iso(rs.getObject(8, OffsetDateTime.class)));
    }

    List<DisputeView> disputes(UUID booking) {
        return jdbc.sql(DISPUTE_SELECT + "WHERE booking_id = :b ORDER BY created_at, id").param("b", booking).query(BookingRepository::disputeRow).list();
    }

    List<DisputeView> openDisputes() {
        return jdbc.sql(DISPUTE_SELECT + "WHERE status = 'open' ORDER BY created_at, id LIMIT 200").query(BookingRepository::disputeRow).list();
    }

    /** Control's dispute queue: every status, newest first, with order context (no consumer identity). */
    List<ControlDisputeView> controlDisputes() {
        return jdbc.sql("""
                SELECT d.id, d.booking_id, d.reason, d.description, d.status, d.resolution, d.created_at, d.resolved_at,
                       b.order_number, o.title, p.name, sp.name, b.price_type, b.price_from, b.currency, b.slot_start,
                       (SELECT ev.created_at FROM booking_event ev WHERE ev.booking_id = b.id AND ev.to_status = 'completed' ORDER BY ev.id DESC LIMIT 1)
                FROM dispute d
                JOIN booking_request b ON b.id = d.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = b.partner_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                ORDER BY d.created_at DESC, d.id DESC LIMIT 200""")
                .query((rs, n) -> new ControlDisputeView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6),
                        iso(rs.getObject(7, OffsetDateTime.class)),
                        rs.getObject(8, OffsetDateTime.class) == null ? null : iso(rs.getObject(8, OffsetDateTime.class)),
                        rs.getString(9), rs.getString(10), rs.getString(11), rs.getString(12),
                        rs.getString(13), rs.getObject(14, Integer.class), rs.getString(15),
                        iso(rs.getObject(16, OffsetDateTime.class)),
                        rs.getObject(17, OffsetDateTime.class) == null ? null : iso(rs.getObject(17, OffsetDateTime.class)))).list();
    }

    Optional<DisputeView> dispute(UUID id) {
        return jdbc.sql(DISPUTE_SELECT + "WHERE id = :id").param("id", id).query(BookingRepository::disputeRow).optional();
    }

    /** Guarded UPDATE: only an open dispute can be decided, exactly once. */
    boolean resolveDispute(UUID id, String outcome, String resolution, String by) {
        return jdbc.sql("UPDATE dispute SET status = :o, resolution = :r, resolved_by = :by, resolved_at = current_timestamp WHERE id = :id AND status = 'open'")
                .param("o", outcome).param("r", resolution).param("by", by).param("id", id).update() == 1;
    }

    /** Guarded UPDATE: only the opening consumer can withdraw an open dispute, exactly once. */
    boolean cancelDispute(UUID id, String consumer) {
        return jdbc.sql("UPDATE dispute SET status = 'cancelled', resolved_at = current_timestamp WHERE id = :id AND consumer_subject = :c AND status = 'open'")
                .param("id", id).param("c", consumer).update() == 1;
    }

    // ---- dispute threads (messages and their photos) ------------------------------------------------------------------

    /** A thread photo row (all the service needs to confirm, serve or clean it up). */
    record ThreadPhoto(UUID id, String owner, String contentType, int sizeBytes, String storageKey, String status, String createdAt) {}

    private static ThreadPhoto threadPhotoRow(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new ThreadPhoto(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4), rs.getString(5), rs.getString(6),
                iso(rs.getObject(7, OffsetDateTime.class)));
    }

    private static final String THREAD_PHOTO_SELECT =
            "SELECT id, owner_subject, content_type, size_bytes, storage_key, status, created_at FROM thread_photo ";

    static ThreadPhotoView threadPhotoView(ThreadPhoto p) {
        return new ThreadPhotoView(p.id(), p.contentType(), p.sizeBytes(), p.status(), p.createdAt());
    }

    /** One message with its attached photos, or empty. Photos load in their own query and are grouped by message. */
    Optional<ThreadMessageView> disputeMessage(UUID id) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM dispute_message WHERE id = :id").param("id", id)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        iso(rs.getObject(4, OffsetDateTime.class)))).optional()
                .map(m -> withDisputePhotos(m, photosOfDisputeMessage(id)));
    }

    List<ThreadMessageView> disputeMessages(UUID disputeId) {
        var messages = jdbc.sql("SELECT id, author_role, body, created_at FROM dispute_message WHERE dispute_id = :d ORDER BY created_at, id")
                .param("d", disputeId)
                .query((rs, n) -> new ThreadMessageView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), List.of(),
                        iso(rs.getObject(4, OffsetDateTime.class)))).list();
        var links = jdbc.sql(THREAD_PHOTO_SELECT.replace("FROM thread_photo", ", dispute_message_id FROM thread_photo") + "WHERE dispute_id = :d AND dispute_message_id IS NOT NULL ORDER BY created_at, id")
                .param("d", disputeId)
                .query((rs, n) -> new java.util.AbstractMap.SimpleEntry<>(rs.getObject(8, UUID.class), threadPhotoRow(rs, n))).list();
        java.util.Map<UUID, List<ThreadPhoto>> byMessage = new java.util.LinkedHashMap<>();
        for (var e : links) byMessage.computeIfAbsent(e.getKey(), k -> new java.util.ArrayList<>()).add(e.getValue());
        List<ThreadMessageView> out = new java.util.ArrayList<>();
        for (var m : messages) out.add(withDisputePhotos(m, byMessage.getOrDefault(m.id(), List.of())));
        return out;
    }

    private ThreadMessageView withDisputePhotos(ThreadMessageView m, List<ThreadPhoto> photos) {
        List<ThreadPhotoView> views = new java.util.ArrayList<>();
        for (var p : photos) views.add(threadPhotoView(p));
        return new ThreadMessageView(m.id(), m.authorRole(), m.body(), views, m.createdAt());
    }

    private List<ThreadPhoto> photosOfDisputeMessage(UUID messageId) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE dispute_message_id = :m ORDER BY created_at, id")
                .param("m", messageId).query(BookingRepository::threadPhotoRow).list();
    }

    /** Inserts the message; false when the client-generated id already exists (a retry). */
    boolean insertDisputeMessage(UUID id, UUID disputeId, String role, String author, String body) {
        return jdbc.sql("INSERT INTO dispute_message(id, dispute_id, author_role, author_subject, body) VALUES (:id, :d, :r, :a, :b) ON CONFLICT (id) DO NOTHING")
                .param("id", id).param("d", disputeId).param("r", role).param("a", author).param("b", body).update() == 1;
    }

    /** Attaches exactly the listed photos (this dispute, uploaded, not yet attached; the owner's own for a consumer). */
    boolean attachDisputePhotos(UUID disputeId, UUID messageId, String ownerOrNull, List<UUID> ids) {
        if (ids.isEmpty()) return true;
        String ownerCheck = ownerOrNull == null ? "TRUE" : "owner_subject = :o";
        var q = jdbc.sql("UPDATE thread_photo SET dispute_message_id = :m WHERE dispute_id = :d AND dispute_message_id IS NULL AND status = 'uploaded' AND " + ownerCheck + " AND id IN (:ids)")
                .param("m", messageId).param("d", disputeId).param("ids", ids);
        if (ownerOrNull != null) q.param("o", ownerOrNull);
        return q.update() == ids.size();
    }

    int openDisputePhotos(String owner, UUID disputeId) {
        return jdbc.sql("SELECT count(*) FROM thread_photo WHERE owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL")
                .param("o", owner).param("d", disputeId).query(Integer.class).single();
    }

    List<ThreadPhoto> staleDisputePhotos(String owner, UUID disputeId, java.time.Instant before) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL AND status = 'requested' AND created_at < :before")
                .param("o", owner).param("d", disputeId).param("before", java.sql.Timestamp.from(before)).query(BookingRepository::threadPhotoRow).list();
    }

    boolean deleteOpenDisputePhoto(String owner, UUID disputeId, UUID id) {
        return jdbc.sql("DELETE FROM thread_photo WHERE id = :id AND owner_subject = :o AND dispute_id = :d AND dispute_message_id IS NULL")
                .param("id", id).param("o", owner).param("d", disputeId).update() == 1;
    }

    void insertDisputePhoto(UUID id, String owner, UUID disputeId, String contentType, int sizeBytes, String key) {
        jdbc.sql("INSERT INTO thread_photo(id, owner_subject, dispute_id, content_type, size_bytes, storage_key) VALUES (:id, :o, :d, :c, :s, :k)")
                .param("id", id).param("o", owner).param("d", disputeId).param("c", contentType).param("s", sizeBytes).param("k", key).update();
    }

    Optional<ThreadPhoto> disputePhoto(UUID id) {
        return jdbc.sql(THREAD_PHOTO_SELECT + "WHERE id = :id").param("id", id).query(BookingRepository::threadPhotoRow).optional();
    }

    boolean markDisputePhotoUploaded(UUID id) {
        return jdbc.sql("UPDATE thread_photo SET status = 'uploaded', uploaded_at = current_timestamp WHERE id = :id AND status = 'requested'")
                .param("id", id).update() == 1;
    }

    Optional<String> uploadedDisputePhotoKey(UUID disputeId, UUID photoId) {
        return jdbc.sql("SELECT storage_key FROM thread_photo WHERE id = :id AND dispute_id = :d AND status = 'uploaded'")
                .param("id", photoId).param("d", disputeId).query(String.class).optional();
    }

    Optional<UUID> disputeMessageDispute(UUID messageId) {
        return jdbc.sql("SELECT dispute_id FROM dispute_message WHERE id = :id").param("id", messageId).query(UUID.class).optional();
    }

    Optional<UUID> disputePhotoDispute(UUID photoId) {
        return jdbc.sql("SELECT dispute_id FROM thread_photo WHERE id = :id").param("id", photoId).query(UUID.class).optional();
    }
}
