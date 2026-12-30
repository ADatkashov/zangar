package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.PromoModels.Quote;
import com.zangar.homeservices.marketing.domain.PromoEligibility;

/** Quoting inputs, reservations and the money ledger (mkt_promo_redemption, mkt_ledger_entry). */
@Repository
public class PromoRedemptionRepository {
    private static final String PROMO_COLUMNS = """
            id, code, kind, value, audience_rule, service_code, partner_id, personal_subject, min_order_tenge,
            max_discount_tenge, starts_at, ends_at, total_limit, per_user_limit, budget_tenge, reserved_tenge,
            spent_tenge, funding, platform_share_bps, active""";

    /** The price snapshot of a service offer. */
    public record Offer(UUID partnerId, String priceType, int priceFrom, boolean active) {}

    /** An order with the inputs of its server-side amount. */
    public record OrderPricing(UUID id, UUID partnerId, String consumer, String status, String priceType, Integer priceFrom,
                               long approvedEstimatesTenge, long approvedEstimates) {}

    public record Live(String code, String kind, long orderAmountTenge, long discountTenge, long platformFundedTenge,
                       long partnerFundedTenge, String funding) {}

    public record Reservation(UUID id, UUID promoId, long discountTenge, long platformFundedTenge, long partnerFundedTenge,
                              Long maxDiscountTenge) {}

    private final JdbcClient jdbc;

    PromoRedemptionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Offer> findOffer(UUID offerId) {
        return jdbc.sql("SELECT partner_id, price_type, offer_price(id, price_type, price_from) AS price_from, active FROM service_offer WHERE id = :id").param("id", offerId)
                .query((rs, n) -> new Offer(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getBoolean(4)))
                .optional();
    }

    /**
     * With {@code lock} the order row is held first and read afterwards, so the estimates seen are those committed before
     * the lock. NO KEY: the key share a history event takes must not be blocked (payments lock the intent first).
     */
    public Optional<OrderPricing> findOrder(UUID orderId, boolean lock) {
        if (lock) {
            jdbc.sql("SELECT id FROM booking_request WHERE id = :id FOR NO KEY UPDATE").param("id", orderId).query(UUID.class).optional();
        }
        return jdbc.sql("""
                SELECT b.id, b.partner_id, b.consumer_subject, b.status, b.price_type, b.price_from,
                       (SELECT coalesce(sum(e.amount_tenge), 0) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved'),
                       (SELECT count(*) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved')
                FROM booking_request b WHERE b.id = :id""").param("id", orderId)
                .query((rs, n) -> new OrderPricing(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getString(5), (Integer) rs.getObject(6), rs.getLong(7), rs.getLong(8)))
                .optional();
    }

    /** Money has reached the order, whether or not part of it was returned later. */
    public boolean orderPaid(UUID orderId) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM payment_intent WHERE order_id = :o AND status IN ('succeeded', 'partially_refunded', 'refunded'))")
                .param("o", orderId).query(Boolean.class).single();
    }

    public Optional<PromoEligibility.Promo> findPromo(String code, boolean lock) {
        return jdbc.sql("SELECT " + PROMO_COLUMNS + " FROM mkt_promo_code WHERE code = :c" + (lock ? " FOR UPDATE" : "")).param("c", code)
                .query((rs, n) -> new PromoEligibility.Promo(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                        rs.getString(6), rs.getObject(7, UUID.class), rs.getString(8), rs.getLong(9), (Long) rs.getObject(10),
                        rs.getObject(11, OffsetDateTime.class), rs.getObject(12, OffsetDateTime.class), (Integer) rs.getObject(13),
                        rs.getInt(14), (Long) rs.getObject(15), rs.getLong(16), rs.getLong(17), rs.getString(18), rs.getInt(19), rs.getBoolean(20)))
                .optional();
    }

    public long otherLiveOrders(String consumer, UUID excludeOrder) {
        return jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :c AND status NOT IN ('cancelled', 'declined')"
                + (excludeOrder == null ? "" : " AND id <> :ex")).param("c", consumer)
                .params(excludeOrder == null ? java.util.Map.of() : java.util.Map.of("ex", excludeOrder)).query(Long.class).single();
    }

    public long liveUses(UUID promoId) {
        return jdbc.sql("SELECT count(*) FROM mkt_promo_redemption WHERE promo_id = :p AND status IN ('reserved', 'redeemed')")
                .param("p", promoId).query(Long.class).single();
    }

    public long liveUses(UUID promoId, String consumer) {
        return jdbc.sql("SELECT count(*) FROM mkt_promo_redemption WHERE promo_id = :p AND consumer_subject = :c AND status IN ('reserved', 'redeemed')")
                .param("p", promoId).param("c", consumer).query(Long.class).single();
    }

    public Optional<Live> liveRedemption(UUID orderId) {
        return jdbc.sql("""
                SELECT p.code, p.kind, r.order_amount_tenge, r.discount_tenge, r.platform_funded_tenge, r.partner_funded_tenge, p.funding
                FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                WHERE r.order_id = :o AND r.status IN ('reserved', 'redeemed')""").param("o", orderId)
                .query((rs, n) -> new Live(rs.getString(1), rs.getString(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6), rs.getString(7)))
                .optional();
    }

    public void insertReservation(UUID id, UUID promoId, UUID orderId, String consumer, Quote q, String idempotencyKey, Long maxDiscountTenge) {
        jdbc.sql("""
                INSERT INTO mkt_promo_redemption (id, promo_id, order_id, consumer_subject, status, order_amount_tenge,
                    discount_tenge, platform_funded_tenge, partner_funded_tenge, idempotency_key, max_discount_tenge)
                VALUES (:id, :promo, :order, :c, 'reserved', :amount, :d, :pf, :prf, :key, :cap)
                """).param("id", id).param("promo", promoId).param("order", orderId).param("c", consumer)
                .param("amount", q.orderAmountTenge()).param("d", q.discountTenge()).param("pf", q.platformFundedTenge())
                .param("prf", q.partnerFundedTenge()).param("key", idempotencyKey).param("cap", maxDiscountTenge).update();
    }

    public void addReserved(UUID promoId, long discountTenge) {
        jdbc.sql("UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge + :d WHERE id = :id")
                .param("d", discountTenge).param("id", promoId).update();
    }

    public Optional<Reservation> lockRedemption(UUID orderId, String status) {
        return jdbc.sql("SELECT id, promo_id, discount_tenge, platform_funded_tenge, partner_funded_tenge, max_discount_tenge FROM mkt_promo_redemption WHERE order_id = :o AND status = :from FOR UPDATE")
                .param("o", orderId).param("from", status)
                .query((rs, n) -> new Reservation(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getLong(3), rs.getLong(4), rs.getLong(5), (Long) rs.getObject(6)))
                .optional();
    }

    public PromoEligibility.Promo termsOf(UUID promoId) {
        return jdbc.sql("SELECT code FROM mkt_promo_code WHERE id = :id").param("id", promoId).query(String.class).optional()
                .flatMap(code -> findPromo(code, false)).orElseThrow();
    }

    public void reprice(UUID redemptionId, long orderAmountTenge, long discountTenge, long platformTenge) {
        jdbc.sql("""
                UPDATE mkt_promo_redemption SET order_amount_tenge = :amount, discount_tenge = :d, platform_funded_tenge = :pf,
                    partner_funded_tenge = :prf, updated_at = current_timestamp WHERE id = :id""")
                .param("amount", orderAmountTenge).param("d", discountTenge).param("pf", platformTenge)
                .param("prf", discountTenge - platformTenge).param("id", redemptionId).update();
    }

    public void lockPromo(UUID promoId) {
        jdbc.sql("SELECT id FROM mkt_promo_code WHERE id = :id FOR UPDATE").param("id", promoId).query(UUID.class).single();
    }

    /** Moves the discount between the reserved and spent totals: kind is release, redeem or reverse. */
    public void applyToPromoTotals(String kind, UUID promoId, long discountTenge) {
        String sql = switch (kind) {
            case "release" -> "UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge - :d WHERE id = :id";
            case "redeem" -> "UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge - :d, spent_tenge = spent_tenge + :d WHERE id = :id";
            default -> "UPDATE mkt_promo_code SET spent_tenge = spent_tenge - :d WHERE id = :id";
        };
        jdbc.sql(sql).param("d", discountTenge).param("id", promoId).update();
    }

    public void setRedemptionStatus(UUID redemptionId, String status) {
        jdbc.sql("UPDATE mkt_promo_redemption SET status = :to, updated_at = current_timestamp WHERE id = :id")
                .param("to", status).param("id", redemptionId).update();
    }

    public void ledger(UUID promo, UUID redemption, String kind, long platform, long partner) {
        for (Object[] leg : new Object[][] {{"platform", platform}, {"partner", partner}}) {
            long amount = (Long) leg[1];
            if (amount > 0) {
                jdbc.sql("INSERT INTO mkt_ledger_entry (promo_id, redemption_id, kind, funding, amount_tenge) VALUES (:p, :r, :k, :f, :a)")
                        .param("p", promo).param("r", redemption).param("k", kind).param("f", leg[0]).param("a", amount).update();
            }
        }
    }
}
