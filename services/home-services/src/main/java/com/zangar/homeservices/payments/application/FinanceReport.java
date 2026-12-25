package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.web.ApiException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Cohorts by capture day. All successful reversals through the report snapshot are included. */
@Service
public class FinanceReport {
    record Order(UUID intentId, UUID orderId, String orderNumber, UUID partnerId, String partnerName,
                 OffsetDateTime capturedAt, String status, int model, Integer bps, int amountTenge,
                 int refundedTenge, long commissionTenge, long payableTenge, long adjustmentTenge,
                 long discrepancyTenge, String provider, Long transferredTenge, Integer acquiringTenge,
                 long outstandingTenge, long debtTenge) {}
    public record Totals(long gmvTenge, long retainedTenge, long refundsTenge, long commissionTenge, long payableTenge) {}

    public Totals totals() {
        Totals online = jdbc.sql("""
                SELECT coalesce(sum(i.amount_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS gmv_tenge,
                    coalesce(sum(i.amount_tenge - i.refunded_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS retained_tenge,
                    coalesce(sum(i.refunded_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS refunds_tenge,
                    coalesce(sum(CASE s.kind WHEN 'platform_commission' THEN s.amount_tenge
                        WHEN 'commission_reversal' THEN -s.amount_tenge END),0) AS commission_tenge,
                    coalesce(sum(CASE s.kind WHEN 'partner_payable' THEN s.amount_tenge
                        WHEN 'partner_clawback' THEN -s.amount_tenge END),0) AS payable_tenge
                FROM payment_settlement s JOIN payment_intent i ON i.id=s.intent_id
                """).query(Totals.class).single();
        long[] direct = jdbc.sql("""
                SELECT coalesce(sum(amount_tenge),0), coalesce(sum(refunded_tenge),0) FROM payment_intent
                WHERE mode='direct' AND status IN ('succeeded','partially_refunded','refunded')
                """).query((rs,n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        return new Totals(online.gmvTenge()+direct[0], online.retainedTenge()+direct[0]-direct[1], online.refundsTenge()+direct[1],
                online.commissionTenge(), online.payableTenge());
    }

    public record View(long gmvTenge, long refundsTenge, long commissionTenge, long payableTenge,
                Long transferredTenge, Long acquiringTenge, BigDecimal effectiveBps,
                long discrepancies, long outstandingTenge, long debtTenge, List<Order> orders, List<CommissionRules.Terms> currentTerms,
                long directReceivedTenge) {}

    private final JdbcClient jdbc;
    private final int fallback;
    private final PaymentModes modes;
    public FinanceReport(JdbcClient jdbc, PaymentModes modes,
                  @org.springframework.beans.factory.annotation.Value("${zangar.payments.commission-bps:0}") int fallback) {
        this.jdbc = jdbc;
        this.modes = modes;
        this.fallback = fallback;
    }

    @Transactional(readOnly = true)
    public View own(String subject, LocalDate from, LocalDate to) {
        UUID partner = com.zangar.homeservices.partners.application.PartnerAccess.require(jdbc, subject,
                com.zangar.homeservices.partners.domain.Permission.FINANCE_READ);
        return report(from,to,partner,null,null,null);
    }

    public View report(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
        if (to.isBefore(from) || to.toEpochDay()-from.toEpochDay() > 365)
            throw new ApiException(HttpStatus.BAD_REQUEST,"validation_failed","Choose 1 to 366 days");
        var rows = onlineRows(from, to, partner, city, category, status);
        var direct = directRows(from, to, partner, city, category, status);
        long gross = 0, refunds = 0, fees = 0, payable = 0, differences = 0;
        long directReceived = direct.stream().mapToLong(o -> o.amountTenge() - o.refundedTenge()).sum();
        gross += direct.stream().mapToLong(Order::amountTenge).sum();
        refunds += direct.stream().mapToLong(Order::refundedTenge).sum();
        long outstanding = 0, debt = 0, paid = 0, acquiring = 0;
        boolean anyTransfer = false, feesComplete = !rows.isEmpty();
        for (Order row : rows) {
            outstanding = Math.addExact(outstanding,row.outstandingTenge());
            debt = Math.addExact(debt,row.debtTenge());
            if (row.transferredTenge() != null && !"mock".equals(row.provider())) {
                paid = Math.addExact(paid,row.transferredTenge());
                anyTransfer = true;
            }
            if (row.acquiringTenge() == null || "mock".equals(row.provider())) feesComplete = false;
            else acquiring = Math.addExact(acquiring,row.acquiringTenge());
            gross = Math.addExact(gross, row.amountTenge());
            refunds = Math.addExact(refunds, row.refundedTenge());
            fees = Math.addExact(fees, row.commissionTenge());
            payable = Math.addExact(payable, row.payableTenge());
            if (row.discrepancyTenge() != 0) differences++;
        }
        rows = merged(rows, direct);
        var rate = gross == refunds ? null : BigDecimal.valueOf(fees).movePointRight(4)
                .divide(BigDecimal.valueOf(gross-refunds), 2, RoundingMode.HALF_UP);
        return new View(gross,refunds,fees,payable,anyTransfer ? paid : null,feesComplete ? acquiring : null,
                rate,differences,outstanding,debt,rows,
                partner == null || modes.direct() ? List.of() : CommissionRules.terms(jdbc,partner,fallback), directReceived);
    }

    private java.util.List<Order> onlineRows(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
        var zone = ZoneId.of("Asia/Almaty");
        return jdbc.sql("""
                SELECT i.id AS intent_id,i.order_id,b.order_number,a.partner_id,p.name AS partner_name,
                    a.created_at AS captured_at,i.status,i.pricing_model AS model,i.commission_bps AS bps,
                    i.amount_tenge,i.refunded_tenge,s.fee AS commission_tenge,
                    a.amount_tenge-s.debit AS payable_tenge,s.debit AS adjustment_tenge,
                    i.amount_tenge-i.refunded_tenge-(a.amount_tenge-s.debit)
                        - CASE WHEN i.pricing_model=2 THEN s.fee ELSE 0 END AS discrepancy_tenge,
                    i.provider, r.transfers AS transferred_tenge, r.fee AS acquiring_tenge,
                    greatest(a.amount_tenge-s.debit-coalesce(r.transfers,0),0) AS outstanding_tenge,
                    greatest(coalesce(r.transfers,0)-a.amount_tenge+s.debit,0) AS debt_tenge
                FROM payment_settlement a JOIN payment_intent i ON i.id=a.intent_id
                JOIN partner p ON p.id=a.partner_id JOIN booking_request b ON b.id=i.order_id
                JOIN service_offer o ON o.id=b.offer_id
                CROSS JOIN LATERAL (
                    SELECT sum(CASE kind WHEN 'platform_commission' THEN amount_tenge
                            WHEN 'commission_reversal' THEN -amount_tenge ELSE 0 END) AS fee,
                           sum(CASE WHEN kind='partner_clawback' THEN amount_tenge ELSE 0 END) AS debit
                    FROM payment_settlement WHERE intent_id=i.id
                ) s
                CROSS JOIN LATERAL (
                    SELECT sum(amount_tenge) FILTER (WHERE kind='transfer') AS transfers,
                           max(amount_tenge) FILTER (WHERE kind='acquiring') AS fee
                    FROM payment_receipt WHERE intent_id=i.id
                ) r
                WHERE a.kind='partner_payable' AND a.created_at>=:lo AND a.created_at<:hi
                  AND (CAST(:partner AS uuid) IS NULL OR a.partner_id=:partner)
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id=:category)
                  AND (CAST(:city AS text) IS NULL OR o.city=:city)
                  AND (CAST(:status AS text) IS NULL OR i.status=:status)
                ORDER BY a.created_at DESC,i.id
                """).param("lo",from.atStartOfDay(zone).toOffsetDateTime())
                .param("hi",to.plusDays(1).atStartOfDay(zone).toOffsetDateTime())
                .param("partner",partner).param("city",city).param("category",category).param("status",status)
                .query(Order.class).list();
    }

    /** Money the clients paid straight to the business: no commission, nothing payable or owed. */
    private java.util.List<Order> directRows(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
        var zone = ZoneId.of("Asia/Almaty");
        return jdbc.sql("""
                SELECT i.id AS intent_id,i.order_id,b.order_number,b.partner_id,p.name AS partner_name,
                    i.confirmed_at AS captured_at,i.status,i.pricing_model AS model,i.commission_bps AS bps,
                    i.amount_tenge,i.refunded_tenge,0::bigint AS commission_tenge,0::bigint AS payable_tenge,
                    0::bigint AS adjustment_tenge,0::bigint AS discrepancy_tenge,i.provider,
                    NULL::bigint AS transferred_tenge,NULL::integer AS acquiring_tenge,
                    0::bigint AS outstanding_tenge,0::bigint AS debt_tenge
                FROM payment_intent i JOIN booking_request b ON b.id=i.order_id
                JOIN partner p ON p.id=b.partner_id JOIN service_offer o ON o.id=b.offer_id
                WHERE i.mode='direct' AND i.status IN ('succeeded','partially_refunded','refunded')
                  AND i.confirmed_at>=:lo AND i.confirmed_at<:hi
                  AND (CAST(:partner AS uuid) IS NULL OR b.partner_id=:partner)
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id=:category)
                  AND (CAST(:city AS text) IS NULL OR o.city=:city)
                  AND (CAST(:status AS text) IS NULL OR i.status=:status)
                ORDER BY i.confirmed_at DESC,i.id
                """).param("lo",from.atStartOfDay(zone).toOffsetDateTime())
                .param("hi",to.plusDays(1).atStartOfDay(zone).toOffsetDateTime())
                .param("partner",partner).param("city",city).param("category",category).param("status",status)
                .query(Order.class).list();
    }

    private static java.util.List<Order> merged(java.util.List<Order> online, java.util.List<Order> direct) {
        if (direct.isEmpty()) return online;
        var all = new java.util.ArrayList<>(online);
        all.addAll(direct);
        all.sort(java.util.Comparator.comparing(Order::capturedAt).reversed().thenComparing(Order::intentId));
        return all;
    }
}
