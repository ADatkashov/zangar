package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.application.control.ControlFinanceDtos.*;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.payments.infrastructure.ControlAccrualRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the Control refunds and partner accrual screens 064-065. */
@Service
public class ControlAccrualQueries {
    private final ControlAccrualRepository accruals;

    public ControlAccrualQueries(ControlAccrualRepository accruals) {
        this.accruals = accruals;
    }

    @Transactional(readOnly = true)
    public RefundPage refunds(UUID partnerId, String q, LocalDate from, LocalDate to, int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        var range = FinanceQuery.Range.of(from, to);
        String text = FinanceQuery.text(q);
        var items = accruals.refunds(partnerId, text, range, limit, offset);
        var totals = accruals.refundTotals(partnerId, text, range);
        return new RefundPage(totals.count(), totals.refundedTenge(), items);
    }

    @Transactional(readOnly = true)
    public PayoutPage payouts(String q, LocalDate from, LocalDate to, int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        var range = FinanceQuery.Range.of(from, to);
        String text = FinanceQuery.text(q);
        var items = accruals.payouts(text, range, limit, offset);
        var totals = accruals.payoutTotals(text, range);
        return new PayoutPage(totals.partners(), totals.payableTenge(), totals.clawbackTenge(),
                totals.payableTenge() - totals.clawbackTenge(), items);
    }

    @Transactional(readOnly = true)
    public PayoutDetail payout(UUID partnerId, LocalDate from, LocalDate to, int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        var range = FinanceQuery.Range.of(from, to);
        PayoutRow head = accruals.payout(partnerId, range).orElse(null);
        if (head == null) {
            String name = accruals.partnerName(partnerId)
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
            head = new PayoutRow(partnerId, name, 0, 0, 0, 0, null);
        }
        var legs = accruals.payoutLegs(partnerId, range, limit, offset);
        return new PayoutDetail(head, head.legs(), legs);
    }
}
