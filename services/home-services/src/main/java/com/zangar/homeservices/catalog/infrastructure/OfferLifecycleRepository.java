package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.shared.OrderAmount;
import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Archive state, add-ons, view counters, analytics and moderation of one business's offers. Every write is partner-scoped. */
@Repository
public class OfferLifecycleRepository {
    private final JdbcClient jdbc;

    public OfferLifecycleRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Soft delete: the offer leaves the catalog and cannot be activated, nothing referencing it is touched. Idempotent. */
    public void archive(UUID partnerId, UUID id, String actor) {
        jdbc.sql("UPDATE service_offer SET active = false, archived_at = current_timestamp, archived_by = :a "
                + "WHERE id = :id AND partner_id = :p AND archived_at IS NULL")
                .param("id", id).param("p", partnerId).param("a", actor).update();
    }

    /** Back from the archive as a paused (inactive) offer: the owner publishes it deliberately with activate. */
    public void restore(UUID partnerId, UUID id) {
        jdbc.sql("UPDATE service_offer SET archived_at = NULL, archived_by = NULL WHERE id = :id AND partner_id = :p AND archived_at IS NOT NULL")
                .param("id", id).param("p", partnerId).update();
    }

    public List<ServiceView> withAddons(List<ServiceView> offers) {
        if (offers.isEmpty()) return offers;
        Map<UUID, List<Addon>> byOffer = jdbc.sql("SELECT offer_id, title, price FROM offer_addon WHERE active AND offer_id IN (:ids) ORDER BY sort_order, id")
                .param("ids", offers.stream().map(ServiceView::id).toList())
                .query((rs, n) -> Map.entry(rs.getObject("offer_id", UUID.class), new Addon(rs.getString("title"), rs.getInt("price"))))
                .list().stream().collect(Collectors.groupingBy(Map.Entry::getKey, Collectors.mapping(Map.Entry::getValue, Collectors.toList())));
        return offers.stream().map(o -> o.withAddons(byOffer.getOrDefault(o.id(), List.of()))).toList();
    }

    public ServiceView withAddons(ServiceView offer) { return withAddons(List.of(offer)).get(0); }

    public void replaceAddons(UUID offerId, List<AddonInput> items) {
        jdbc.sql("UPDATE offer_addon SET active = false WHERE offer_id = :o AND active").param("o", offerId).update();
        int order = 0;
        for (AddonInput a : items) {
            jdbc.sql("INSERT INTO offer_addon(id, offer_id, title, price, sort_order) VALUES (:id, :o, :t, :pr, :s)")
                    .param("id", UUID.randomUUID()).param("o", offerId).param("t", a.title().strip()).param("pr", a.price()).param("s", order++).update();
        }
    }

    public void recordView(UUID offerId) {
        jdbc.sql("INSERT INTO offer_view_daily(offer_id, day, views) VALUES (:o, current_date, 1) "
                + "ON CONFLICT (offer_id, day) DO UPDATE SET views = offer_view_daily.views + 1").param("o", offerId).update();
    }

    public ServiceAnalytics analytics(UUID partnerId, UUID offerId, int days) {
        LocalDate from = LocalDate.now().minusDays(days - 1L);
        Map<LocalDate, long[]> byDay = new java.util.TreeMap<>();
        for (int i = 0; i < days; i++) byDay.put(from.plusDays(i), new long[2]);
        jdbc.sql("SELECT day, views FROM offer_view_daily WHERE offer_id = :o AND day >= :f").param("o", offerId).param("f", from)
                .query((rs, n) -> { byDay.get(rs.getObject("day", LocalDate.class))[0] = rs.getLong("views"); return 0; }).list();
        long[] t = new long[5]; // orders, completed, cancelled, declined, revenue
        jdbc.sql("SELECT b.created_at::date AS day, b.status, " + OrderAmount.SQL + " AS amount, d.discount_tenge "
                + "FROM booking_request b LEFT JOIN LATERAL order_promo_discount(b.id) d ON true "
                + "WHERE b.offer_id = :o AND b.partner_id = :p AND b.created_at::date >= :f")
                .param("o", offerId).param("p", partnerId).param("f", from).query((rs, n) -> {
                    byDay.get(rs.getObject("day", LocalDate.class))[1]++;
                    t[0]++;
                    switch (rs.getString("status")) {
                        case "completed" -> { t[1]++; t[4] += payable(rs.getLong("amount"), rs.getLong("discount_tenge")); }
                        case "cancelled" -> t[2]++;
                        case "declined" -> t[3]++;
                        default -> { }
                    }
                    return 0;
                }).list();
        List<AnalyticsDay> daily = new ArrayList<>();
        long views = 0;
        for (var e : byDay.entrySet()) { views += e.getValue()[0]; daily.add(new AnalyticsDay(e.getKey().toString(), e.getValue()[0], e.getValue()[1])); }
        return new ServiceAnalytics(offerId, days, views, t[0], t[1], t[2], t[3], t[4], daily);
    }

    /** As payments charge it: no agreed price adds nothing, and a discount never takes an order below one tenge. */
    private static long payable(long amount, long discount) {
        return amount == 0 ? 0 : Math.max(1, amount - discount);
    }

    public boolean owns(UUID partnerId, UUID offerId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :o AND partner_id = :p)").param("o", offerId).param("p", partnerId)
                .query(Boolean.class).single();
    }

    public boolean moderate(UUID offerId, String state, String reason) {
        return jdbc.sql("UPDATE service_offer SET moderation_state = :s, moderation_reason = :r WHERE id = :id")
                .param("id", offerId).param("s", state).param("r", reason).update() > 0;
    }
}
