package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.FinanceStatement.Order;
import com.zangar.homeservices.payments.domain.FinanceStatement.Totals;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.payments.domain.FinanceQuery.ZONE;

@Repository
public class FinanceReportRepository {
    public record DirectTotals(long receivedTenge, long returnedTenge) {}

    private final JdbcClient jdbc;

    public FinanceReportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Totals onlineTotals() {
        return jdbc.sql("""
                SELECT coalesce(sum(i.amount_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS gmv_tenge,
                    coalesce(sum(i.amount_tenge - i.refunded_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS retained_tenge,
                    coalesce(sum(i.refunded_tenge) FILTER (WHERE s.kind='partner_payable'),0) AS refunds_tenge,
                    coalesce(sum(CASE s.kind WHEN 'platform_commission' THEN s.amount_tenge
                        WHEN 'commission_reversal' THEN -s.amount_tenge END),0) AS commission_tenge,
                    coalesce(sum(CASE s.kind WHEN 'partner_payable' THEN s.amount_tenge
                        WHEN 'partner_clawback' THEN -s.amount_tenge END),0) AS payable_tenge
                FROM payment_settlement s JOIN payment_intent i ON i.id=s.intent_id
                """).query(Totals.class).single();
    }

    public DirectTotals directTotals() {
        return jdbc.sql("""
                SELECT coalesce(sum(amount_tenge),0), coalesce(sum(refunded_tenge),0) FROM payment_intent
                WHERE mode='direct' AND status IN ('succeeded','partially_refunded','refunded')
                """).query((rs,n) -> new DirectTotals(rs.getLong(1), rs.getLong(2))).single();
    }

    public List<Order> onlineRows(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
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
                """).param("lo",from.atStartOfDay(ZONE).toOffsetDateTime())
                .param("hi",to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime())
                .param("partner",partner).param("city",city).param("category",category).param("status",status)
                .query(Order.class).list();
    }

    /** Money the clients paid straight to the business: no commission, nothing payable or owed. */
    public List<Order> directRows(LocalDate from, LocalDate to, UUID partner, String city, UUID category, String status) {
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
                """).param("lo",from.atStartOfDay(ZONE).toOffsetDateTime())
                .param("hi",to.plusDays(1).atStartOfDay(ZONE).toOffsetDateTime())
                .param("partner",partner).param("city",city).param("category",category).param("status",status)
                .query(Order.class).list();
    }
}
