package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.PromoCalculator;
import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Promo codes: definition, eligibility, concurrency-safe reservation and the money register.
 * All amounts are server-derived integer tenge; the client only ever sends a code (never a price or a discount).
 * A reservation locks the promo row, so limits and the budget cannot be exceeded by concurrent requests.
 */
@Service
public class PromoService {
    public static final String SERVICE_ID = "home-services";

    public record PromoView(UUID id, String code, String kind, long value, String audienceRule, String serviceCode,
                            UUID partnerId, boolean personal, long minOrderTenge, Long maxDiscountTenge,
                            String startsAt, String endsAt, Integer totalLimit, int perUserLimit, Long budgetTenge,
                            long reservedTenge, long spentTenge, String funding, int platformShareBps, boolean stackable,
                            boolean active, long redemptions, UUID campaignId, String createdAt) {}

    public record PromoInput(String code, String kind, long value, String audienceRule, String serviceCode, UUID partnerId,
                             String personalSubject, Long minOrderTenge, Long maxDiscountTenge, OffsetDateTime startsAt,
                             OffsetDateTime endsAt, Integer totalLimit, Integer perUserLimit, Long budgetTenge,
                             String funding, Integer platformShareBps, Boolean stackable, UUID campaignId) {}

    public record Quote(String code, String kind, long orderAmountTenge, long discountTenge, long platformFundedTenge,
                        long partnerFundedTenge, long payableTenge, String funding, boolean indicative) {}

    public record RedemptionView(UUID id, UUID promoId, String code, UUID orderId, String status, long orderAmountTenge,
                                 long discountTenge, long platformFundedTenge, long partnerFundedTenge, String createdAt) {}

    record Order(UUID id, UUID partnerId, String consumer, String status, long amountTenge) {}

    private record PromoRow(UUID id, String code, String kind, long value, String audienceRule, String serviceCode,
                            UUID partnerId, String personalSubject, long minOrder, Long maxDiscount, OffsetDateTime startsAt,
                            OffsetDateTime endsAt, Integer totalLimit, int perUserLimit, Long budget, long reserved,
                            long spent, String funding, int shareBps, boolean active) {}

    private static final String PROMO_COLUMNS = """
            id, code, kind, value, audience_rule, service_code, partner_id, personal_subject, min_order_tenge,
            max_discount_tenge, starts_at, ends_at, total_limit, per_user_limit, budget_tenge, reserved_tenge,
            spent_tenge, funding, platform_share_bps, active""";

    private final JdbcClient jdbc;

    PromoService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    // ---- definition (Control and partner) -------------------------------------------------------------------------

    static String normalize(String code) {
        if (code == null) {
            throw new PromoRejection("not_found", "Promo code not found");
        }
        return code.strip().toUpperCase(Locale.ROOT);
    }

    @Transactional
    public PromoView create(String actor, PromoInput in) {
        String code = normalize(in.code());
        String funding = in.funding() == null ? (in.partnerId() == null ? "platform" : "partner") : in.funding();
        int share = switch (funding) {
            case "platform" -> 10_000;
            case "partner" -> 0;
            case "shared" -> in.platformShareBps() == null ? 5_000 : in.platformShareBps();
            default -> throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_funding", "Unknown funding source");
        };
        if (in.startsAt() == null || in.endsAt() == null || !in.endsAt().isAfter(in.startsAt())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The promo period is invalid");
        }
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("""
                    INSERT INTO mkt_promo_code (id, code, kind, value, audience_rule, service_code, partner_id, personal_subject,
                        min_order_tenge, max_discount_tenge, starts_at, ends_at, total_limit, per_user_limit, budget_tenge,
                        funding, platform_share_bps, stackable, campaign_id, created_by)
                    VALUES (:id, :code, :kind, :value, :aud, :svc, :partner, :personal, :min, :max, :starts, :ends, :total,
                        :perUser, :budget, :funding, :share, :stackable, :campaign, :actor)
                    """)
                    .param("id", id).param("code", code).param("kind", in.kind()).param("value", in.value())
                    .param("aud", in.audienceRule() == null ? "any" : in.audienceRule())
                    .param("svc", in.serviceCode()).param("partner", in.partnerId()).param("personal", in.personalSubject())
                    .param("min", in.minOrderTenge() == null ? 0L : in.minOrderTenge()).param("max", in.maxDiscountTenge())
                    .param("starts", in.startsAt()).param("ends", in.endsAt()).param("total", in.totalLimit())
                    .param("perUser", in.perUserLimit() == null ? 1 : in.perUserLimit()).param("budget", in.budgetTenge())
                    .param("funding", funding).param("share", share).param("stackable", in.stackable() != null && in.stackable())
                    .param("campaign", in.campaignId()).param("actor", actor).update();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_code_exists", "This promo code already exists");
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_promo", "The promo parameters are invalid");
        }
        return view(id);
    }

    public PromoView view(UUID id) {
        return jdbc.sql(viewSql() + " WHERE p.id = :id").param("id", id).query((rs, n) -> mapView(rs)).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found"));
    }

    /** {@code partnerId == null} lists every promo (Control); otherwise only that partner's own. */
    public List<PromoView> list(UUID partnerId) {
        String where = partnerId == null ? "" : " WHERE p.partner_id = :partner";
        var spec = jdbc.sql(viewSql() + where + " ORDER BY p.created_at DESC, p.id LIMIT 300");
        if (partnerId != null) {
            spec = spec.param("partner", partnerId);
        }
        return spec.query((rs, n) -> mapView(rs)).list();
    }

    private static String viewSql() {
        return """
                SELECT p.id, p.code, p.kind, p.value, p.audience_rule, p.service_code, p.partner_id, p.personal_subject IS NOT NULL,
                       p.min_order_tenge, p.max_discount_tenge, p.starts_at, p.ends_at, p.total_limit, p.per_user_limit,
                       p.budget_tenge, p.reserved_tenge, p.spent_tenge, p.funding, p.platform_share_bps, p.stackable, p.active,
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')),
                       p.campaign_id, p.created_at
                FROM mkt_promo_code p""";
    }

    private static PromoView mapView(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new PromoView(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                rs.getString(6), rs.getObject(7, UUID.class), rs.getBoolean(8), rs.getLong(9), (Long) rs.getObject(10),
                rs.getObject(11, OffsetDateTime.class).toString(), rs.getObject(12, OffsetDateTime.class).toString(),
                (Integer) rs.getObject(13), rs.getInt(14), (Long) rs.getObject(15), rs.getLong(16), rs.getLong(17),
                rs.getString(18), rs.getInt(19), rs.getBoolean(20), rs.getBoolean(21), rs.getLong(22),
                rs.getObject(23, UUID.class), rs.getObject(24, OffsetDateTime.class).toString());
    }

    /** Deactivation stops new reservations; existing reservations and history are untouched. {@code partnerId} scopes a partner. */
    @Transactional
    public PromoView deactivate(UUID id, UUID partnerId) {
        var spec = jdbc.sql("UPDATE mkt_promo_code SET active = false, deactivated_at = coalesce(deactivated_at, current_timestamp) WHERE id = :id"
                + (partnerId == null ? "" : " AND partner_id = :partner")).param("id", id);
        if (partnerId != null) {
            spec = spec.param("partner", partnerId);
        }
        if (spec.update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "promo_not_found", "Promo code not found");
        }
        return view(id);
    }

    public List<RedemptionView> redemptions(UUID promoId, UUID partnerId) {
        // A partner sees amounts and statuses of its own promo only; the consumer subject is never selected.
        return jdbc.sql("""
                SELECT r.id, r.promo_id, p.code, r.order_id, r.status, r.order_amount_tenge, r.discount_tenge,
                       r.platform_funded_tenge, r.partner_funded_tenge, r.created_at
                FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                WHERE r.promo_id = :id""" + (partnerId == null ? "" : " AND p.partner_id = :partner") + " ORDER BY r.created_at DESC, r.id LIMIT 300")
                .param("id", promoId)
                .params(partnerId == null ? java.util.Map.of() : java.util.Map.of("partner", partnerId))
                .query((rs, n) -> new RedemptionView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3),
                        rs.getObject(4, UUID.class), rs.getString(5), rs.getLong(6), rs.getLong(7), rs.getLong(8), rs.getLong(9),
                        rs.getObject(10, OffsetDateTime.class).toString())).list();
    }

    // ---- quote and reservation (consumer) ---------------------------------------------------------------------------

    /** Quote for a service offer at checkout (before the order exists). The amount is the offer's fixed price snapshot. */
    @Transactional(readOnly = true)
    public Quote quoteForOffer(String consumer, String rawCode, UUID offerId) {
        var offer = jdbc.sql("SELECT partner_id, price_type, price_from, active FROM service_offer WHERE id = :id").param("id", offerId)
                .query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getBoolean(4)})
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        if (!(Boolean) offer[3]) {
            throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        }
        boolean fixed = "fixed".equals(offer[1]);
        if (!fixed && !"from".equals(offer[1])) {
            throw new PromoRejection("price_not_fixed", "A promo applies once the price is agreed");
        }
        PromoRow p = find(normalize(rawCode), false);
        Quote q = evaluate(p, consumer, (UUID) offer[0], ((Integer) offer[2]).longValue(), null);
        // A "from" price is only a starting point: the discount is indicative until the final price is agreed.
        return fixed ? q : new Quote(q.code(), q.kind(), q.orderAmountTenge(), q.discountTenge(), q.platformFundedTenge(),
                q.partnerFundedTenge(), q.payableTenge(), q.funding(), true);
    }

    /** Applies the code to an order: server-derived amount, locked promo row, idempotent per order. */
    @Transactional
    public Quote reserve(String consumer, UUID orderId, String rawCode, String idempotencyKey) {
        Order order = loadOrder(orderId, true);
        if (!order.consumer().equals(consumer)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found");
        }
        if (List.of("cancelled", "declined").contains(order.status())) {
            throw new PromoRejection("order_closed", "The order is closed");
        }
        String code = normalize(rawCode);
        var live = liveRedemption(orderId);
        if (live.isPresent()) {
            // Idempotent replay of the same code returns the existing result; another code needs a release first.
            if (live.get().code().equals(code)) {
                var r = live.get();
                return new Quote(code, r.kind(), r.orderAmountTenge(), r.discountTenge(), r.platformFundedTenge(),
                        r.partnerFundedTenge(), r.orderAmountTenge() - r.discountTenge(), r.funding(), false);
            }
            throw new ApiException(HttpStatus.CONFLICT, "promo_already_applied", "Another promo is already applied to this order");
        }
        PromoRow p = find(code, true); // FOR UPDATE: serialises limit/budget checks for this promo
        Quote q = evaluate(p, consumer, order.partnerId(), order.amountTenge(), orderId);
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("""
                    INSERT INTO mkt_promo_redemption (id, promo_id, order_id, consumer_subject, status, order_amount_tenge,
                        discount_tenge, platform_funded_tenge, partner_funded_tenge, idempotency_key)
                    VALUES (:id, :promo, :order, :c, 'reserved', :amount, :d, :pf, :prf, :key)
                    """).param("id", id).param("promo", p.id()).param("order", orderId).param("c", consumer)
                    .param("amount", q.orderAmountTenge()).param("d", q.discountTenge()).param("pf", q.platformFundedTenge())
                    .param("prf", q.partnerFundedTenge()).param("key", idempotencyKey).update();
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_already_applied", "A promo is already applied to this order");
        }
        jdbc.sql("UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge + :d WHERE id = :id")
                .param("d", q.discountTenge()).param("id", p.id()).update();
        ledger(p.id(), id, "reserve", q.platformFundedTenge(), q.partnerFundedTenge());
        return q;
    }

    /** The customer removes the code before payment. */
    @Transactional
    public void release(String consumer, UUID orderId) {
        Order order = loadOrder(orderId, true);
        if (!order.consumer().equals(consumer)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found");
        }
        releaseOrder(orderId);
    }

    /** reserved -> released (order cancelled/declined or code removed). No-op without a reservation. */
    @Transactional
    public void releaseOrder(UUID orderId) {
        settle(orderId, "reserved", "released", "release");
    }

    /** reserved -> redeemed: called when the payment for the order succeeded. */
    @Transactional
    public void redeemOrder(UUID orderId) {
        settle(orderId, "reserved", "redeemed", "redeem");
    }

    /** redeemed -> reversed: the order was fully refunded or cancelled after payment. History is kept, spend is returned. */
    @Transactional
    public void reverseOrder(UUID orderId) {
        settle(orderId, "redeemed", "reversed", "reverse");
    }

    private void settle(UUID orderId, String from, String to, String kind) {
        var row = jdbc.sql("SELECT id, promo_id, discount_tenge, platform_funded_tenge, partner_funded_tenge FROM mkt_promo_redemption WHERE order_id = :o AND status = :from FOR UPDATE")
                .param("o", orderId).param("from", from)
                .query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getLong(3), rs.getLong(4), rs.getLong(5)})
                .optional();
        if (row.isEmpty()) {
            return;
        }
        Object[] r = row.get();
        UUID promo = (UUID) r[1];
        jdbc.sql("SELECT id FROM mkt_promo_code WHERE id = :id FOR UPDATE").param("id", promo).query(UUID.class).single();
        long d = (Long) r[2];
        String sql = switch (kind) {
            case "release" -> "UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge - :d WHERE id = :id";
            case "redeem" -> "UPDATE mkt_promo_code SET reserved_tenge = reserved_tenge - :d, spent_tenge = spent_tenge + :d WHERE id = :id";
            default -> "UPDATE mkt_promo_code SET spent_tenge = spent_tenge - :d WHERE id = :id";
        };
        jdbc.sql(sql).param("d", d).param("id", promo).update();
        jdbc.sql("UPDATE mkt_promo_redemption SET status = :to, updated_at = current_timestamp WHERE id = :id")
                .param("to", to).param("id", r[0]).update();
        ledger(promo, (UUID) r[0], kind, (Long) r[3], (Long) r[4]);
    }

    // ---- internals -----------------------------------------------------------------------------------------------------

    private void ledger(UUID promo, UUID redemption, String kind, long platform, long partner) {
        for (Object[] leg : new Object[][] {{"platform", platform}, {"partner", partner}}) {
            long amount = (Long) leg[1];
            if (amount > 0) {
                jdbc.sql("INSERT INTO mkt_ledger_entry (promo_id, redemption_id, kind, funding, amount_tenge) VALUES (:p, :r, :k, :f, :a)")
                        .param("p", promo).param("r", redemption).param("k", kind).param("f", leg[0]).param("a", amount).update();
            }
        }
    }

    private record Live(String code, String kind, long orderAmountTenge, long discountTenge, long platformFundedTenge,
                        long partnerFundedTenge, String funding) {}

    private Optional<Live> liveRedemption(UUID orderId) {
        return jdbc.sql("""
                SELECT p.code, p.kind, r.order_amount_tenge, r.discount_tenge, r.platform_funded_tenge, r.partner_funded_tenge, p.funding
                FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                WHERE r.order_id = :o AND r.status IN ('reserved', 'redeemed')""").param("o", orderId)
                .query((rs, n) -> new Live(rs.getString(1), rs.getString(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6), rs.getString(7)))
                .optional();
    }

    /** Server-side order amount: approved estimates when present, else the fixed price snapshot (same rule as payments). */
    Order loadOrder(UUID orderId, boolean lock) {
        var o = jdbc.sql("""
                SELECT b.id, b.partner_id, b.consumer_subject, b.status, b.price_type, b.price_from,
                       (SELECT coalesce(sum(e.amount_tenge), 0) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved'),
                       (SELECT count(*) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved')
                FROM booking_request b WHERE b.id = :id""" + (lock ? " FOR UPDATE OF b" : "")).param("id", orderId)
                .query((rs, n) -> new Object[] {rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4),
                        rs.getString(5), (Integer) rs.getObject(6), rs.getLong(7), rs.getLong(8)})
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found"));
        long amount;
        if ((Long) o[7] > 0) {
            amount = (Long) o[6];
        } else if ("fixed".equals(o[4]) && o[5] != null) {
            amount = ((Integer) o[5]).longValue();
        } else {
            throw new PromoRejection("price_not_fixed", "A promo applies once the price is agreed");
        }
        return new Order((UUID) o[0], (UUID) o[1], (String) o[2], (String) o[3], amount);
    }

    private PromoRow find(String code, boolean lock) {
        return jdbc.sql("SELECT " + PROMO_COLUMNS + " FROM mkt_promo_code WHERE code = :c" + (lock ? " FOR UPDATE" : "")).param("c", code)
                .query((rs, n) -> new PromoRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                        rs.getString(6), rs.getObject(7, UUID.class), rs.getString(8), rs.getLong(9), (Long) rs.getObject(10),
                        rs.getObject(11, OffsetDateTime.class), rs.getObject(12, OffsetDateTime.class), (Integer) rs.getObject(13),
                        rs.getInt(14), (Long) rs.getObject(15), rs.getLong(16), rs.getLong(17), rs.getString(18), rs.getInt(19), rs.getBoolean(20)))
                .optional().orElseThrow(() -> new PromoRejection("not_found", "Promo code not found"));
    }

    /** Every eligibility rule in one place. {@code excludeOrder} is the order being priced (ignored by first/repeat checks). */
    private Quote evaluate(PromoRow p, String consumer, UUID orderPartner, long amount, UUID excludeOrder) {
        OffsetDateTime now = OffsetDateTime.now();
        if (!p.active()) throw new PromoRejection("inactive", "This promo code is not active");
        if (now.isBefore(p.startsAt())) throw new PromoRejection("not_started", "This promo code is not valid yet");
        if (!now.isBefore(p.endsAt())) throw new PromoRejection("expired", "This promo code has expired");
        if (p.serviceCode() != null && !SERVICE_ID.equals(p.serviceCode())) throw new PromoRejection("wrong_service", "This promo code is for another service");
        if (p.partnerId() != null && !p.partnerId().equals(orderPartner)) throw new PromoRejection("wrong_partner", "This promo code is for another company");
        if (p.personalSubject() != null && !p.personalSubject().equals(consumer)) throw new PromoRejection("not_found", "Promo code not found");
        long others = jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :c AND status NOT IN ('cancelled', 'declined')"
                + (excludeOrder == null ? "" : " AND id <> :ex")).param("c", consumer)
                .params(excludeOrder == null ? java.util.Map.of() : java.util.Map.of("ex", excludeOrder)).query(Long.class).single();
        if ("first_order".equals(p.audienceRule()) && others > 0) throw new PromoRejection("not_first_order", "This promo code is for a first order only");
        if ("repeat_order".equals(p.audienceRule()) && others == 0) throw new PromoRejection("not_repeat_order", "This promo code is for a repeat order only");
        if (p.totalLimit() != null) {
            long used = jdbc.sql("SELECT count(*) FROM mkt_promo_redemption WHERE promo_id = :p AND status IN ('reserved', 'redeemed')")
                    .param("p", p.id()).query(Long.class).single();
            if (used >= p.totalLimit()) throw new PromoRejection("limit_reached", "This promo code has been fully used");
        }
        long mine = jdbc.sql("SELECT count(*) FROM mkt_promo_redemption WHERE promo_id = :p AND consumer_subject = :c AND status IN ('reserved', 'redeemed')")
                .param("p", p.id()).param("c", consumer).query(Long.class).single();
        if (mine >= p.perUserLimit()) throw new PromoRejection("user_limit_reached", "You have already used this promo code");
        PromoCalculator.Discount d = PromoCalculator.compute(
                new PromoCalculator.Rule(p.kind(), p.value(), p.minOrder(), p.maxDiscount(), p.shareBps()), amount);
        if (p.budget() != null && p.reserved() + p.spent() + d.discountTenge() > p.budget()) {
            throw new PromoRejection("budget_exhausted", "The promo budget is exhausted");
        }
        return new Quote(p.code(), p.kind(), amount, d.discountTenge(), d.platformFundedTenge(), d.partnerFundedTenge(),
                d.payableTenge(), p.funding(), false);
    }
}
