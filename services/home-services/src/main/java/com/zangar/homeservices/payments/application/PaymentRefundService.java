package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.PaymentLifecycle;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import java.util.Optional;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.payments.domain.OrderRefunded;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Provider refunds of online payments, idempotent by the caller's refund key. */
@Service
public class PaymentRefundService {
    private final PaymentProvider provider;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;

    private final ApplicationEventPublisher published;

    PaymentRefundService(PaymentProvider provider, SettlementLedger ledger, PaymentIntentRepository intents,
                         PaymentEventRepository events, ApplicationEventPublisher published) {
        this.published = published;
        this.provider = provider;
        this.ledger = ledger;
        this.intents = intents;
        this.events = events;
    }

    @Transactional
    public IntentView refund(UUID intentId, Integer amountTenge, UUID key, String actor) {
        return refund(intentId, amountTenge, key, actor, null, null);
    }

    /** {@code reason} and {@code disputeId} are written with the event: payment history is append-only. */
    @Transactional
    public IntentView refund(UUID intentId, Integer amountTenge, UUID key, String actor, String reason, UUID disputeId) {
        IntentRow in = intents.lockById(intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (key != null) {
            var prior = events.priorRefundRequest(intentId, key);
            if (prior.isPresent()) {
                if (prior.get() != (amountTenge == null ? -1 : amountTenge.intValue()))
                    throw invalidState("Refund key reused with a different amount");
                return intents.viewById(intentId);
            }
        }
        if (PaymentModes.DIRECT.equals(in.mode())) {
            throw invalidState("Money of a direct payment is returned by the business; record a return instead");
        }
        PaymentLifecycle.requireRefundable(in);
        int amount = PaymentLifecycle.refundAmount(in, Optional.ofNullable(amountTenge));
        if (!"refunded".equals(provider.refund(in.draft(), amount).status())) throw invalidState("Refund not confirmed");
        int refunded = in.refunded() + amount;
        intents.recordRefunded(intentId, refunded, PaymentLifecycle.statusAfterRefund(refunded, in.amount()));
        events.refunded(intentId, key, provider.id(), amount, amountTenge, actor, reason, disputeId);
        ledger.reverseSettlement(in, amount);
        if (refunded == in.amount()) published.publishEvent(new OrderRefunded(in.orderId()));
        return intents.viewById(intentId);
    }
}
