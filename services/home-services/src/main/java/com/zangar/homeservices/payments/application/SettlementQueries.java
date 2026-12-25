package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

@Service
public class SettlementQueries {
    private final JdbcClient jdbc;

    SettlementQueries(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record SettlementEntryView(UUID id, String kind, int amountTenge, UUID partnerId, String provider, String createdAt) {}

    /** Control's payments list row: intent facts joined to its order/partner (never the consumer subject). */
    public record ControlPaymentView(UUID intentId, UUID orderId, String orderNumber, String serviceTitle,
                                     String partnerName, String status, String provider,
                                     int amountTenge, int commissionTenge, int refundedTenge,
                                     String currency, String createdAt) {}

    /** Control's per-partner settlement accrual (slots 064-065): simulated ledger legs, NOT paid-out transfers. */
    public record ControlPayoutView(UUID partnerId, String partnerName, long payableTenge, long clawbackTenge,
                                    long netTenge, long legs, String lastAt) {}

    /** One settlement leg of a partner accrual with its order number (slot 065 details). */
    public record PayoutLegView(UUID id, String kind, int amountTenge, String provider, String createdAt,
                                UUID intentId, String orderNumber) {}

    /** Simulated settlement for one intent: legs plus the net amounts they sum to (see PAYMENTS.md). */
    public record SettlementView(UUID intentId, String status, String provider, int amountTenge, int commissionTenge,
                                 int refundedTenge, int partnerPayableTenge, int platformCommissionTenge,
                                 List<SettlementEntryView> entries) {}

    /**
     * Partner finance summary over the settlement ledger the service itself wrote: payable legs minus
     * clawback legs (refunds). "Today" is the Asia/Almaty calendar day of the leg (the business timezone
     * the slot grid already uses). Simulated accounting only until a real PSP settles for real (see
     * PAYMENTS.md); the amounts are always sums over stored legs, never client-supplied.
     */
    public record PartnerFinanceView(String currency, long todayRevenueTenge, long totalPayableTenge,
                                     long succeededPayments, long refundedTenge, Long todayAverageTenge) {}

    /** Control's payments list: every intent newest first, capped; consumer identity never leaves the service. */
    @Transactional(readOnly = true)
    public List<ControlPaymentView> controlPayments() {
        return jdbc.sql("""
                        SELECT pi.id, pi.order_id, b.order_number, o.title, p.name, pi.status, pi.provider,
                               pi.amount_tenge, pi.commission_tenge, pi.refunded_tenge, pi.currency, pi.created_at
                        FROM payment_intent pi
                        JOIN booking_request b ON b.id = pi.order_id
                        JOIN service_offer o ON o.id = b.offer_id
                        JOIN partner p ON p.id = b.partner_id
                        ORDER BY pi.created_at DESC, pi.id DESC LIMIT 500""")
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
                    return new ControlPaymentView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                            rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7),
                            rs.getInt(8), rs.getInt(9), rs.getInt(10), rs.getString(11),
                            created == null ? null : created.toString());
                }).list();
    }

    /** Per-partner accruals from the settlement ledger (payable minus clawbacks), largest net first. */
    @Transactional(readOnly = true)
    public List<ControlPayoutView> controlPayouts(UUID partnerId) {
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
                    OffsetDateTime last = rs.getObject(6, OffsetDateTime.class);
                    return new ControlPayoutView(rs.getObject(1, UUID.class), rs.getString(2),
                            payable, clawback, payable - clawback, rs.getLong(5),
                            last == null ? null : last.toString());
                }).list();
    }

    /** Accrual legs of one partner, newest first (slot 065 details). */
    @Transactional(readOnly = true)
    public List<PayoutLegView> controlPayoutLegs(UUID partnerId) {
        return jdbc.sql("""
                        SELECT s.id, s.kind, s.amount_tenge, s.provider, s.created_at, s.intent_id, b.order_number
                        FROM payment_settlement s
                        JOIN payment_intent pi ON pi.id = s.intent_id
                        JOIN booking_request b ON b.id = pi.order_id
                        WHERE s.partner_id = :p AND s.kind IN ('partner_payable', 'partner_clawback')
                        ORDER BY s.created_at DESC, s.id DESC LIMIT 200""")
                .param("p", partnerId)
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject(5, OffsetDateTime.class);
                    return new PayoutLegView(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3),
                            rs.getString(4), created == null ? null : created.toString(),
                            rs.getObject(6, UUID.class), rs.getString(7));
                }).list();
    }

    // ---- settlement view (Control) -----------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public SettlementView settlement(UUID intentId) {
        IntentRow in = jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id")
                .param("id", intentId).query(IntentRow::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        List<SettlementEntryView> entries = jdbc.sql("""
                        SELECT id, kind, amount_tenge, partner_id, provider, created_at FROM payment_settlement
                        WHERE intent_id = :i ORDER BY created_at,
                            CASE kind WHEN 'partner_payable' THEN 0 WHEN 'platform_commission' THEN 1 ELSE 2 END, created_at
                        """)
                .param("i", intentId)
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
                    return new SettlementEntryView(rs.getObject("id", UUID.class), rs.getString("kind"), rs.getInt("amount_tenge"),
                            rs.getObject("partner_id", UUID.class), rs.getString("provider"),
                            created == null ? null : created.toString());
                }).list();
        int payable = 0;
        int commission = 0;
        for (SettlementEntryView e : entries) {
            switch (e.kind()) {
                case "partner_payable" -> payable += e.amountTenge();
                case "partner_clawback" -> payable -= e.amountTenge();
                case "commission_reversal" -> commission -= e.amountTenge();
                case "platform_commission" -> commission += e.amountTenge();
                default -> { }
            }
        }
        return new SettlementView(in.id(), in.status(), in.provider(), in.amount(), in.commission(), in.refunded(),
                payable, commission, entries);
    }

    // ---- partner finance summary -----------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public PartnerFinanceView partnerFinance(String subject) {
        UUID partnerId = com.zangar.homeservices.partners.application.PartnerAccess.require(jdbc, subject,
                com.zangar.homeservices.partners.domain.Permission.FINANCE_READ);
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
