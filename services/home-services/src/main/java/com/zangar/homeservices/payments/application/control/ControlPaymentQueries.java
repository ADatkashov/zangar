package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.control.ControlFinanceDtos.*;
import com.zangar.homeservices.payments.domain.DirectMethods;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.SettlementNet;
import com.zangar.homeservices.payments.infrastructure.ControlAccrualRepository;
import com.zangar.homeservices.payments.infrastructure.ControlPaymentRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Read side of the Control payment screens 061-063: bounded payment pages, one payment, reconciliation. */
@Service
public class ControlPaymentQueries {
    private final ControlPaymentRepository payments;
    private final ControlAccrualRepository accruals;
    private final PaymentModes modes;
    private final DirectReturns returns;

    public ControlPaymentQueries(ControlPaymentRepository payments, ControlAccrualRepository accruals, PaymentModes modes,
                                 DirectReturns returns) {
        this.payments = payments;
        this.accruals = accruals;
        this.modes = modes;
        this.returns = returns;
    }

    private static String blank(String v) {
        return v == null || v.isBlank() ? null : v.strip();
    }

    @Transactional(readOnly = true)
    public PaymentPage payments(String status, String provider, String mode, String method, UUID partnerId, String q, LocalDate from, LocalDate to,
                         int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        if (blank(status) != null && !FinanceQuery.STATUSES.contains(status)) throw FinanceQuery.bad("Unknown status");
        if (blank(provider) != null && provider.length() > 40) throw FinanceQuery.bad("Unknown provider");
        if (blank(mode) != null && !List.of(PaymentModes.DIRECT, PaymentModes.ONLINE).contains(mode)) throw FinanceQuery.bad("Unknown mode");
        if (blank(method) != null && !method.matches(DirectMethods.REGEX)) throw FinanceQuery.bad("Unknown method");
        var range = FinanceQuery.Range.of(from, to);
        var filter = new ControlPaymentRepository.Filter(blank(status), blank(provider), partnerId, range, FinanceQuery.text(q),
                blank(mode), blank(method));
        var items = payments.page(filter, limit, offset);
        PaymentSummary summary = payments.summary(filter);
        return new PaymentPage(summary.payments(), summary, items);
    }

    @Transactional(readOnly = true)
    public PaymentDetail payment(UUID intentId) {
        PaymentRow row = payments.row(intentId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "payment_not_found", "Payment not found"));
        var parties = payments.parties(intentId);
        List<Leg> legs = payments.legs(intentId);
        var net = SettlementNet.of(legs, Leg::kind, Leg::amountTenge);
        List<TimelineEvent> timeline = payments.timeline(intentId);
        List<RefundRow> refunds = accruals.refundsOf(intentId);
        int refundable = PaymentModes.DIRECT.equals(row.mode()) ? returns.returnable(intentId)
                : List.of("succeeded", "partially_refunded").contains(row.status()) ? row.amountTenge() - row.refundedTenge() : 0;
        return new PaymentDetail(row, parties.consumerSubject(), parties.providerRef(), net.partnerPayableTenge(),
                net.platformCommissionTenge(), refundable, legs, timeline, refunds, returns.of(intentId));
    }

    public PaymentModeView paymentMode() {
        var blockers = modes.onlineBlockers();
        return new PaymentModeView(modes.mode(), modes.provider(), 0, blockers.isEmpty(), blockers);
    }

    @Transactional(readOnly = true)
    public Reconciliation reconciliation() {
        Awaiting awaiting = payments.awaitingConfirmation();
        Count unpaid = payments.unpaidCompleted();
        Received received = payments.received();
        Count rejected = payments.rejected();
        return new Reconciliation(awaiting, unpaid, received, rejected, payments.openReturns("requested"), payments.openReturns("sent"));
    }
}
