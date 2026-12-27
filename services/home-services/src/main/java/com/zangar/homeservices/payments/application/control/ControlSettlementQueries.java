package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.application.control.ControlSettlementViews.*;
import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.SettlementNet;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.SettlementQueryRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Control's view of the simulated settlement ledger. */
@Service
public class ControlSettlementQueries {
    private final SettlementQueryRepository settlements;
    private final PaymentIntentRepository intents;

    public ControlSettlementQueries(SettlementQueryRepository settlements, PaymentIntentRepository intents) {
        this.settlements = settlements;
        this.intents = intents;
    }

    @Transactional(readOnly = true)
    public List<ControlPaymentView> controlPayments() {
        return settlements.payments();
    }

    @Transactional(readOnly = true)
    public List<ControlPayoutView> controlPayouts(UUID partnerId) {
        return settlements.payouts(partnerId);
    }

    @Transactional(readOnly = true)
    public List<PayoutLegView> controlPayoutLegs(UUID partnerId) {
        return settlements.payoutLegs(partnerId);
    }

    @Transactional(readOnly = true)
    public SettlementView settlement(UUID intentId) {
        IntentRow in = intents.byId(intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        List<SettlementEntryView> entries = settlements.entries(intentId);
        var net = SettlementNet.of(entries, SettlementEntryView::kind, SettlementEntryView::amountTenge);
        return new SettlementView(in.id(), in.status(), in.provider(), in.amount(), in.commission(), in.refunded(),
                net.partnerPayableTenge(), net.platformCommissionTenge(), entries);
    }
}
