package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.domain.OfferHours;
import com.zangar.homeservices.media.domain.PhotoStorage;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalTime;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class OfferCatalogRepository {
    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    public OfferCatalogRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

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
                coverUrl(rs.getString("cover_key")), rs.getObject("archived_at") != null, rs.getString("service_type"),
                rs.getInt("visit_fee"), rs.getString("moderation_state"), List.of());
    }

    /** The city and the category of the service are switched on (the same rule as ordering). */
    private static final String ORDERABLE = """
            EXISTS (SELECT 1 FROM city ci WHERE ci.slug = service_offer.city AND ci.active)
              AND (service_offer.category_id IS NULL OR EXISTS (SELECT 1 FROM service_category sc
                    WHERE sc.id = service_offer.category_id AND sc.active AND (sc.cities IS NULL OR service_offer.city = ANY(sc.cities))))""";

    /** Rating and review count come from published reviews of completed orders, never from what a partner typed. */
    private static final String PUBLISHED_RATING = """
            (SELECT round(avg(r.rating), 1) FROM booking_request b JOIN review r ON r.booking_id = b.id
               AND r.consumer_subject = b.consumer_subject AND r.published
             WHERE b.offer_id = service_offer.id AND b.status = 'completed') AS rating,
            (SELECT count(*)::int FROM booking_request b JOIN review r ON r.booking_id = b.id
               AND r.consumer_subject = b.consumer_subject AND r.published
             WHERE b.offer_id = service_offer.id AND b.status = 'completed') AS reviews,
            """;

    private static final String OFFER_COLUMNS = "id, title, summary, price_from, currency, city, master_name, master_photo_url, "
            + PUBLISHED_RATING + "included, work_start, work_end, slot_minutes, active, category_id, archived_at, service_type, visit_fee, moderation_state, "
            + "coalesce((SELECT i.image_key FROM service_offer_image i WHERE i.offer_id = service_offer.id AND i.available ORDER BY i.sort_order, i.id LIMIT 1), image_key) AS cover_key";

    /** What a customer pays: the price after a running special offer. The partner's own views keep the base price. */
    private static final String CUSTOMER_COLUMNS = OFFER_COLUMNS.replace("price_from,", "offer_price(id, price_type, price_from) AS price_from,");

    public UUID createOffer(UUID partnerId, CreateOffer o, OfferHours hours, String moderation) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, master_photo_url,
                  rating, reviews, included, work_start, work_end, slot_minutes, category_id, service_type, visit_fee, moderation_state)
                VALUES (:id, :partner, :city, :title, :summary, :price,
                  COALESCE(NULLIF(:master, ''), (SELECT left(name, 120) FROM partner WHERE id = :partner)), :photo, NULL, 0, :included,
                  :ws, :we, :slot, :cat, :type, :fee, :mod)""")
                .param("id", id).param("partner", partnerId).param("city", o.city()).param("title", o.title())
                .param("summary", o.summary()).param("price", o.priceFrom()).param("master", o.masterName() == null ? "" : o.masterName().strip())
                .param("photo", o.masterPhotoUrl())
                .param("included", o.included() == null ? "" : String.join("\n", o.included()))
                .param("ws", hours.start())
                .param("we", hours.end())
                .param("slot", hours.minutes()).param("cat", o.categoryId())
                .param("type", o.serviceType() == null ? "home" : o.serviceType())
                .param("fee", o.visitFee() == null ? 0 : o.visitFee()).param("mod", moderation).update();
        return id;
    }

    public List<CategoryView> categories(boolean onlyActive) {
        return jdbc.sql("SELECT id, title_ru, title_kk, title_en, sort_order, active FROM service_category"
                        + (onlyActive ? " WHERE active" : "") + " ORDER BY sort_order, title_en, id")
                .query((rs, n) -> new CategoryView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getBoolean(6))).list();
    }

    public boolean cityActive(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c AND active)").param("c", slug).query(Boolean.class).single();
    }

    public boolean categoryActive(UUID id) {
        return jdbc.sql("SELECT count(*) FROM service_category WHERE id = :id AND active").param("id", id).query(Long.class).single() > 0;
    }

    public UUID createCategory(CategoryInput c) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_category(id, title_ru, title_kk, title_en, sort_order, active) VALUES (:id, :ru, :kk, :en, :o, :a)")
                .param("id", id).param("ru", c.titleRu().strip()).param("kk", c.titleKk().strip()).param("en", c.titleEn().strip())
                .param("o", c.sortOrder() == null ? 100 : c.sortOrder()).param("a", c.active() == null || c.active()).update();
        return id;
    }

    public boolean updateCategory(UUID id, CategoryInput c) {
        return jdbc.sql("UPDATE service_category SET title_ru = :ru, title_kk = :kk, title_en = :en, sort_order = :o, active = :a WHERE id = :id")
                .param("id", id).param("ru", c.titleRu().strip()).param("kk", c.titleKk().strip()).param("en", c.titleEn().strip())
                .param("o", c.sortOrder() == null ? 100 : c.sortOrder()).param("a", c.active() == null || c.active()).update() > 0;
    }

    /** Control moderates the catalog: deactivating hides the offer from customers; existing orders are untouched. */
    public boolean setOfferActive(UUID id, boolean active) {
        return jdbc.sql("UPDATE service_offer SET active = :a WHERE id = :id").param("id", id).param("a", active).update() > 0;
    }

    public List<ServiceView> activeOffers(String city, UUID category) {
        return jdbc.sql("SELECT " + CUSTOMER_COLUMNS + " FROM service_offer WHERE active AND moderation_state = 'approved' AND " + ORDERABLE + " AND city = :c AND (CAST(:cat AS uuid) IS NULL OR category_id = :cat) ORDER BY created_at, id LIMIT 100")
                .withQueryTimeout(3) // Bound the shared query as well as the callers waiting on it.
                .param("c", city).param("cat", category).query(this::offerRow).list();
    }

    public Optional<ServiceView> activeOffer(UUID id) {
        return jdbc.sql("SELECT " + CUSTOMER_COLUMNS + " FROM service_offer WHERE active AND moderation_state = 'approved' AND " + ORDERABLE + " AND id = :id").param("id", id)
                .query(this::offerRow).optional();
    }

    public List<ServiceView> offersOf(UUID partnerId) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE partner_id = :p ORDER BY created_at, id")
                .param("p", partnerId).query(this::offerRow).list();
    }

    /** Soft removal: the runtime role has no DELETE. Scoped to the partner; the catalog only lists active offers. */
    public void deactivateOffer(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = :id AND partner_id = :p AND active")
                .param("id", id).param("p", partnerId).update();
    }

    /** Scoped to the partner. Returns false when the offer is not theirs (or does not exist). */
    public boolean updateOffer(UUID partnerId, UUID id, UpdateOffer o, OfferHours hours) {
        return jdbc.sql("""
                UPDATE service_offer SET title = :title, summary = :summary, price_from = :price, master_name = :master,
                  included = :included, work_start = :ws, work_end = :we, slot_minutes = :slot, category_id = COALESCE(CAST(:cat AS uuid), category_id),
                  service_type = coalesce(:type, service_type), visit_fee = coalesce(:fee, visit_fee)
                WHERE id = :id AND partner_id = :p AND archived_at IS NULL""")
                .param("id", id).param("p", partnerId).param("title", o.title().strip()).param("summary", o.summary().strip())
                .param("price", o.priceFrom()).param("master", o.masterName().strip())
                .param("included", o.included() == null ? "" : String.join("\n", o.included()))
                .param("ws", hours.start()).param("we", hours.end())
                .param("slot", hours.minutes()).param("cat", o.categoryId())
                .param("type", o.serviceType()).param("fee", o.visitFee()).update() > 0;
    }

    public void activateOffer(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET active = true WHERE id = :id AND partner_id = :p AND NOT active AND archived_at IS NULL")
                .param("id", id).param("p", partnerId).update();
    }

    /** Future requests that still occupy a slot of this offer: the grid must not move under them. */
    public long openFutureBookings(UUID offerId) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE offer_id = :o AND slot_start > current_timestamp "
                + "AND status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')")
                .param("o", offerId).query(Long.class).single();
    }

    public Optional<ServiceView> offerOf(UUID partnerId, UUID id) {
        return jdbc.sql("SELECT " + OFFER_COLUMNS + " FROM service_offer WHERE id = :id AND partner_id = :p")
                .param("id", id).param("p", partnerId).query(this::offerRow).optional();
    }

    public String offerCoverUrl(UUID offerId) {
        return jdbc.sql("SELECT image_key FROM service_offer WHERE id = :id AND image_key IS NOT NULL").param("id", offerId).query(String.class).optional().map(this::coverUrl).orElse(null);
    }

    /** Control's catalog: every offer with its partner, including inactive ones. */
    public List<ControlServiceView> controlServices() {
        return jdbc.sql("SELECT o.id, o.title, p.name, o.city, o.price_from, o.active, o.category_id, o.featured, o.created_at "
                        + "FROM service_offer o JOIN partner p ON p.id = o.partner_id ORDER BY o.featured DESC, o.active DESC, p.name, o.title, o.id LIMIT 500")
                .query((rs, n) -> new ControlServiceView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getInt(5), rs.getBoolean(6), rs.getObject(7, UUID.class), rs.getBoolean(8),
                        WireTime.iso(rs.getObject(9, OffsetDateTime.class)))).list();
    }
}
