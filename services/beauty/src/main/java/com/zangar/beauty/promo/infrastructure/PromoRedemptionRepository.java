package com.zangar.beauty.promo.infrastructure;

import com.zangar.beauty.promo.domain.PromoQuote;
import com.zangar.beauty.shared.Shards;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Reservations of promo codes on appointments, the money register and what an appointment must show for them. */
@Repository
public class PromoRedemptionRepository {
    /** The appointment a code is applied to. */
    public record Visit(UUID partnerId, String consumer, String status, long amountTenge, String priceType,
                        String paymentStatus) {}

    /** The offered services of a new booking: their salon and summed price. */
    public record Offer(UUID partnerId, long amountTenge, boolean fixed) {}

    public record Reservation(UUID id, UUID promoId, long discountTenge, long platformFundedTenge,
                              long businessFundedTenge) {}

    private final JdbcClient jdbc;
    private final Shards shards;

    PromoRedemptionRepository(JdbcClient jdbc, Shards shards) {
        this.jdbc = jdbc;
        this.shards = shards;
    }

    /** Locks the appointment, then reads it in a second statement so that changes committed meanwhile are seen. */
    public Optional<Visit> lockVisit(UUID appointmentId) {
        jdbc.sql("SELECT 1 FROM appointment_request WHERE id = :id FOR NO KEY UPDATE").param("id", appointmentId)
                .query((rs, i) -> 0).list();
        return jdbc.sql("""
                        SELECT a.partner_id, a.consumer_subject, a.status, a.price_from_tenge, a.price_type, pay.status AS payment
                        FROM appointment_request a LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id
                        WHERE a.id = :id
                        """)
                .param("id", appointmentId)
                .query((rs, i) -> new Visit(rs.getObject("partner_id", UUID.class), rs.getString("consumer_subject"),
                        rs.getString("status"), rs.getLong("price_from_tenge"), rs.getString("price_type"),
                        rs.getString("payment")))
                .optional();
    }

    /** Empty when a service is unknown, hidden, or the services are not of one salon. */
    public Optional<Offer> offer(java.util.List<UUID> serviceIds) {
        return jdbc.sql("""
                        SELECT min(o.partner_id::text)::uuid AS partner_id, sum(o.price_from_tenge) AS amount,
                               bool_and(o.price_type = 'fixed') AS fixed
                        FROM service_offer o JOIN partner p ON p.id = o.partner_id AND p.active AND p.suspended_at IS NULL
                        WHERE o.id IN (:ids) AND o.active AND o.suspended_at IS NULL
                        HAVING count(*) = :count AND count(DISTINCT o.partner_id) = 1
                        """)
                .param("ids", serviceIds).param("count", serviceIds.size())
                .query((rs, i) -> new Offer(rs.getObject("partner_id", UUID.class), rs.getLong("amount"), rs.getBoolean("fixed")))
                .optional();
    }

    /** Live appointments of the client on every shard, without the one being priced. */
    public long otherLiveVisits(String consumer, UUID excluded) {
        String sql = "SELECT count(*) FROM appointment_request WHERE consumer_subject = ? "
                + "AND status NOT IN ('cancelled', 'declined') AND id IS DISTINCT FROM CAST(? AS uuid) "
                + "AND NOT coalesce(city_id = ANY(CAST(? AS uuid[])), false)";
        long total = jdbc.sql(sql).params(consumer, excluded, shards.elsewhere()).query(Long.class).single();
        if (shards.several()) {
            String current = shards.current();
            for (String code : shards.codes()) {
                if (!code.equals(current)) {
                    total += shards.client(code).sql(sql).params(consumer, excluded, shards.elsewhere(code))
                            .query(Long.class).single();
                }
            }
        }
        return total;
    }

    public long liveUses(UUID promoId) {
        return jdbc.sql("SELECT count(*) FROM beauty_promo_redemption WHERE promo_id = :p AND status IN ('reserved', 'redeemed')")
                .param("p", promoId).query(Long.class).single();
    }

    public long liveUses(UUID promoId, String consumer) {
        return jdbc.sql("SELECT count(*) FROM beauty_promo_redemption WHERE promo_id = :p AND consumer_subject = :c "
                        + "AND status IN ('reserved', 'redeemed')")
                .param("p", promoId).param("c", consumer).query(Long.class).single();
    }

    /** The code live on the appointment, with the amounts fixed when it was applied. */
    public Optional<PromoQuote> live(UUID appointmentId) {
        return jdbc.sql("""
                        SELECT p.code, p.kind, r.order_amount_tenge, r.discount_tenge, r.platform_funded_tenge,
                               r.business_funded_tenge, p.funding
                        FROM beauty_promo_redemption r JOIN beauty_promo_code p ON p.id = r.promo_id
                        WHERE r.appointment_id = :a AND r.status IN ('reserved', 'redeemed')
                        """)
                .param("a", appointmentId)
                .query((rs, i) -> new PromoQuote(rs.getString(1), rs.getString(2), rs.getLong(3), rs.getLong(4),
                        rs.getLong(5), rs.getLong(6), rs.getLong(3) - rs.getLong(4), rs.getString(7), false))
                .optional();
    }

    public void reserve(UUID id, UUID promoId, UUID appointmentId, String consumer, PromoQuote q) {
        jdbc.sql("""
                        INSERT INTO beauty_promo_redemption (id, promo_id, appointment_id, consumer_subject, status,
                            order_amount_tenge, discount_tenge, platform_funded_tenge, business_funded_tenge)
                        VALUES (:id, :promo, :appointment, :consumer, 'reserved', :amount, :discount, :platform, :business)
                        """)
                .param("id", id).param("promo", promoId).param("appointment", appointmentId).param("consumer", consumer)
                .param("amount", q.orderAmountTenge()).param("discount", q.discountTenge())
                .param("platform", q.platformFundedTenge()).param("business", q.businessFundedTenge()).update();
        jdbc.sql("UPDATE beauty_promo_code SET reserved_tenge = reserved_tenge + :d WHERE id = :id")
                .param("d", q.discountTenge()).param("id", promoId).update();
        ledger(id, "reserve", q.platformFundedTenge(), q.businessFundedTenge());
    }

    /** Locks the codes these appointments hold in one fixed order, so two batch releases cannot deadlock. */
    public void lockCodesOf(java.util.List<UUID> appointmentIds) {
        jdbc.sql("SELECT id FROM beauty_promo_code WHERE id IN (SELECT promo_id FROM beauty_promo_redemption "
                        + "WHERE appointment_id IN (:ids) AND status = 'reserved') ORDER BY id FOR UPDATE")
                .param("ids", appointmentIds).query(UUID.class).list();
    }

    public Optional<Reservation> lockRedemption(UUID appointmentId, String status) {
        return jdbc.sql("SELECT id, promo_id, discount_tenge, platform_funded_tenge, business_funded_tenge "
                        + "FROM beauty_promo_redemption WHERE appointment_id = :a AND status = :status FOR UPDATE")
                .param("a", appointmentId).param("status", status)
                .query((rs, i) -> new Reservation(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getLong(3),
                        rs.getLong(4), rs.getLong(5)))
                .optional();
    }

    /** {@code kind} release, redeem or reverse moves the discount between the reserved and spent totals. */
    public void settle(Reservation r, String kind, String status) {
        String totals = switch (kind) {
            case "release" -> "reserved_tenge = reserved_tenge - :d";
            case "redeem" -> "reserved_tenge = reserved_tenge - :d, spent_tenge = spent_tenge + :d";
            case "reverse" -> "spent_tenge = spent_tenge - :d";
            default -> throw new IllegalArgumentException(kind);
        };
        jdbc.sql("UPDATE beauty_promo_code SET " + totals + " WHERE id = :id")
                .param("d", r.discountTenge()).param("id", r.promoId()).update();
        jdbc.sql("UPDATE beauty_promo_redemption SET status = :status, updated_at = current_timestamp WHERE id = :id")
                .param("status", status).param("id", r.id()).update();
        ledger(r.id(), kind, r.platformFundedTenge(), r.businessFundedTenge());
    }

    /** A payment not yet claimed follows what is due now; claimed and confirmed amounts stay. */
    public void repricePayment(UUID appointmentId) {
        jdbc.sql("""
                        UPDATE appointment_payment pay SET amount_tenge = CASE WHEN a.final_price_status = 'accepted'
                                THEN a.final_price_tenge ELSE a.price_from_tenge END - coalesce((
                                SELECT r.discount_tenge FROM beauty_promo_redemption r
                                WHERE r.appointment_id = a.id AND r.status IN ('reserved', 'redeemed')), 0),
                            version = pay.version + 1, updated_at = current_timestamp
                        FROM appointment_request a
                        WHERE a.id = pay.appointment_id AND pay.appointment_id = :a AND pay.status IN ('created', 'disputed')
                        """)
                .param("a", appointmentId).update();
    }

    private void ledger(UUID redemption, String kind, long platform, long business) {
        entry(redemption, kind, "platform", platform);
        entry(redemption, kind, "business", business);
    }

    private void entry(UUID redemption, String kind, String funding, long amount) {
        if (amount > 0) {
            jdbc.sql("INSERT INTO beauty_promo_ledger (redemption_id, kind, funding, amount_tenge) VALUES (:r, :k, :f, :a)")
                    .param("r", redemption).param("k", kind).param("f", funding).param("a", amount).update();
        }
    }
}
