package com.zangar.homeservices.payments.application.business;

import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerItem;
import com.zangar.homeservices.payments.application.business.PartnerPaymentViews.PartnerPage;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.payments.infrastructure.PartnerPaymentRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A company's payment list with totals; {@code partner} was resolved from the token by the caller. */
@Service
public class PartnerPaymentQueries {
    private final PartnerPaymentRepository payments;
    private final DirectReturns returns;

    public PartnerPaymentQueries(PartnerPaymentRepository payments, DirectReturns returns) {
        this.payments = payments;
        this.returns = returns;
    }

    @Transactional(readOnly = true)
    public PartnerPage partnerPayments(UUID partner, String status, LocalDate from, LocalDate to, int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        if (status != null && !FinanceQuery.STATUSES.contains(status)) throw FinanceQuery.bad("Unknown status");
        var range = FinanceQuery.Range.of(from, to);
        List<PartnerItem> items = payments.items(partner, status, range, limit, offset)
                .stream().map(i -> new PartnerItem(i.payment(), i.serviceTitle(), returns.of(i.payment().id()))).toList();
        long total = payments.count(partner, status, range);
        var sums = payments.sums(partner, range);
        return new PartnerPage(total, sums.awaitingConfirmation(), sums.receivedTenge(), sums.returnedTenge(), sums.commissionTenge(), items);
    }
}
