package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerFinanceView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.ControlPaymentView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.ControlPayoutView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.PayoutLegView;
import com.zangar.homeservices.payments.application.control.ControlSettlementViews.SettlementEntryView;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.infrastructure.SqlTimes.iso;

/** Read side of the settlement ledger. */
@Repository
public class SettlementQueryRepository {
    private final JdbcClient jdbc;

    public SettlementQueryRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Every intent newest first, capped; consumer identity never leaves the service. */
    public List<ControlPaymentView> payments() {
        return jdbc.sql("""
                        SELECT pi.id, pi.order_id, b.order_number, o.title, p.name, pi.status, pi.provider,
                               pi.amount_tenge, pi.commission_tenge, pi.refunded_tenge, pi.currency, pi.created_at
                        FROM payment_intent pi
                        JOIN booking_request b ON b.id = pi.order_id
                        JOIN service_offer o ON o.id = b.offer_id
                        JOIN partner p ON p.id = b.partner_id
                        ORDER BY pi.created_at DESC, pi.id DESC LIMIT 500""")
                .query((rs, n) -> new ControlPaymentView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7),
                        rs.getInt(8), rs.getInt(9), rs.getInt(10), rs.getString(11),
                        iso(rs, "created_at"))).list();
    }

    /** Per-partner accruals (payable minus clawbacks), largest net first. */
    public List<ControlPayoutView> payouts(UUID partnerId) {
        return jdbc.sql("""
                        SELECT s.partner_id, p.name,
                               sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'),
                               sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'),
                               count(*), max(s.created_at)
                        FROM payment_settlement s JOIN partner p ON p.id = s.partner_id
                        WHERE s.kind IN ('partner_payable', 'partner_clawback')
                          AND (CAST(:partner AS uuid) IS NULL OR s.partner_id = :partner)
                        GROUP BY s.partner_id, p.name
                        ORDER BY (sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable')
                                  - coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0)) DESC,
                                 p.name LIMIT 500""")
                .param("partner", partnerId)
                .query((rs, n) -> {
                    long payable = rs.getLong(3);
                    long clawback = rs.getLong(4);
                    return new ControlPayoutView(rs.getObject(1, UUID.class), rs.getString(2),
                            payable, clawback, payable - clawback, rs.getLong(5), iso(rs, 6));
                }).list();
    }

    public List<PayoutLegView> payoutLegs(UUID partnerId) {
        return jdbc.sql("""
                        SELECT s.id, s.kind, s.amount_tenge, s.provider, s.created_at, s.intent_id, b.order_number
                        FROM payment_settlement s
                        JOIN payment_intent pi ON pi.id = s.intent_id
                        JOIN booking_request b ON b.id = pi.order_id
                        WHERE s.partner_id = :p AND s.kind IN ('partner_payable', 'partner_clawback')
                        ORDER BY s.created_at DESC, s.id DESC LIMIT 200""")
                .param("p", partnerId)
                .query((rs, n) -> new PayoutLegView(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3),
                        rs.getString(4), iso(rs, 5),
                        rs.getObject(6, UUID.class), rs.getString(7))).list();
    }

    public List<SettlementEntryView> entries(UUID intentId) {
        return jdbc.sql("""
                        SELECT id, kind, amount_tenge, partner_id, provider, created_at FROM payment_settlement
                        WHERE intent_id = :i ORDER BY created_at,
                            CASE kind WHEN 'partner_payable' THEN 0 WHEN 'platform_commission' THEN 1 ELSE 2 END, created_at
                        """)
                .param("i", intentId)
                .query((rs, n) -> new SettlementEntryView(rs.getObject("id", UUID.class), rs.getString("kind"), rs.getInt("amount_tenge"),
                        rs.getObject("partner_id", UUID.class), rs.getString("provider"), iso(rs, "created_at"))).list();
    }

    public PartnerFinanceView partnerFinance(UUID partnerId) {
        return jdbc.sql("""
                WITH captures AS (
                  SELECT s.intent_id, i.amount_tenge, i.refunded_tenge, s.created_at
                  FROM payment_settlement s JOIN payment_intent i ON i.id=s.intent_id
                  WHERE s.partner_id=:p AND s.kind='partner_payable'
                  UNION ALL
                  SELECT i.id, i.amount_tenge, i.refunded_tenge, i.confirmed_at FROM payment_intent i
                  WHERE i.settlement_partner_id=:p AND i.mode='direct' AND i.status IN ('succeeded','partially_refunded','refunded')
                ), totals AS (
                  SELECT count(*) AS payments, coalesce(sum(refunded_tenge),0) AS refunds,
                         round(avg(amount_tenge) FILTER (WHERE (created_at AT TIME ZONE 'Asia/Almaty')::date
                              = (now() AT TIME ZONE 'Asia/Almaty')::date))::bigint AS average
                  FROM captures
                ), legs AS (
                  SELECT created_at, CASE kind WHEN 'partner_payable' THEN amount_tenge
                                           WHEN 'partner_clawback' THEN -amount_tenge END AS amount
                  FROM payment_settlement WHERE partner_id=:p
                )
                SELECT payments, refunds, average,
                       (SELECT coalesce(sum(amount),0) FROM legs) AS payable,
                       (SELECT coalesce(sum(amount),0) FROM legs WHERE (created_at AT TIME ZONE 'Asia/Almaty')::date
                            = (now() AT TIME ZONE 'Asia/Almaty')::date)
                       + (SELECT coalesce(sum(amount_tenge - refunded_tenge),0) FROM payment_intent WHERE settlement_partner_id=:p
                            AND mode='direct' AND status IN ('succeeded','partially_refunded','refunded')
                            AND (confirmed_at AT TIME ZONE 'Asia/Almaty')::date = (now() AT TIME ZONE 'Asia/Almaty')::date) AS today
                FROM totals
                """).param("p", partnerId).query((rs,n) ->
                        new PartnerFinanceView("KZT",rs.getLong("today"),rs.getLong("payable"),
                                rs.getLong("payments"),rs.getLong("refunds"),(Long)rs.getObject("average"))).single();
    }
}
