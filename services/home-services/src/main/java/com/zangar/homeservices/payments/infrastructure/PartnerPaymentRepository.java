package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerItem;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** A company's own payment list; every query is scoped to the company. */
@Repository
public class PartnerPaymentRepository {
    private static final String WHERE = " WHERE b.partner_id = :p AND (CAST(:from AS timestamptz) IS NULL OR pi.created_at >= :from)"
            + " AND (CAST(:to AS timestamptz) IS NULL OR pi.created_at < :to)";
    private static final String BY_STATUS = WHERE + " AND (CAST(:st AS text) IS NULL OR pi.status = :st)";

    public record Sums(long awaitingConfirmation, long receivedTenge, long returnedTenge, long commissionTenge) {}

    private final JdbcClient jdbc;

    public PartnerPaymentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Rows without their returns. */
    public List<PartnerItem> items(UUID partner, String status, FinanceQuery.Range range, int limit, int offset) {
        return jdbc.sql("SELECT " + PaymentIntentRepository.VIEW_COLUMNS
                        + ", (SELECT o.title FROM service_offer o WHERE o.id = b.offer_id) AS service_title"
                        + PaymentIntentRepository.VIEW_FROM.stripTrailing() + BY_STATUS + " ORDER BY pi.created_at DESC, pi.id LIMIT :limit OFFSET :offset")
                .param("p", partner).param("st", status).param("from", range.from()).param("to", range.to())
                .param("limit", limit).param("offset", offset)
                .query((rs, n) -> new PartnerItem(PaymentIntentRepository.view(rs, n), rs.getString("service_title"), List.of())).list();
    }

    public long count(UUID partner, String status, FinanceQuery.Range range) {
        return jdbc.sql("SELECT count(*)" + PaymentIntentRepository.VIEW_FROM.stripTrailing() + BY_STATUS)
                .param("p", partner).param("st", status).param("from", range.from()).param("to", range.to()).query(Long.class).single();
    }

    public Sums sums(UUID partner, FinanceQuery.Range range) {
        return jdbc.sql("SELECT count(*) FILTER (WHERE pi.mode = 'direct' AND pi.status = 'processing'),"
                        + " coalesce(sum(pi.amount_tenge) FILTER (WHERE pi.status IN ('succeeded','partially_refunded','refunded')), 0),"
                        + " coalesce(sum(pi.refunded_tenge), 0),"
                        + " coalesce(sum(pi.commission_tenge) FILTER (WHERE pi.status IN ('succeeded','partially_refunded','refunded')), 0)"
                        + PaymentIntentRepository.VIEW_FROM.stripTrailing() + WHERE)
                .param("p", partner).param("from", range.from()).param("to", range.to())
                .query((rs, n) -> new Sums(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
    }
}
