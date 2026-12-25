package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.Commission;
import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.SettlementRepository;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;

/** Posts settlement entries under the caller's intent lock and transaction. */
@Service
public class SettlementLedger {
    private final SettlementRepository settlements;
    private final PaymentProvider provider;
    private final ApplicationEventPublisher events;

    public SettlementLedger(SettlementRepository settlements, PaymentProvider provider, ApplicationEventPublisher events) {
        this.settlements = settlements;
        this.provider = provider;
        this.events = events;
    }

    private UUID recipient(IntentRow in) {
        return in.partner() == null ? settlements.partnerOf(in.orderId()) : in.partner();
    }

    private void leg(UUID intentId, UUID partnerId, String kind, int amountTenge) {
        settlements.addLeg(intentId, partnerId, kind, amountTenge, provider.id());
    }

    public void reverseSettlement(IntentRow in, int amount) {
        int reversal = Commission.reversal(in.amount() - in.refunded(), amount, in.bps());
        if (amount > reversal) leg(in.id(), recipient(in), "partner_clawback", amount - reversal);
        if (reversal > 0) leg(in.id(), null, "commission_reversal", reversal);
    }

    /**
     * Records the settlement legs for a newly succeeded intent, once: the partner's payable leg (the
     * order amount) and, when configured, the platform commission leg. Simulated accounting only --
     * a real payout is executed by the PSP/bank outside this ledger (see PAYMENTS.md).
     */
    public void recordSettlement(IntentRow in) {
        if (settlements.settled(in.id())) return;
        leg(in.id(), recipient(in), "partner_payable", in.amount() - (in.bps() == null ? 0 : in.commission()));
        if (in.commission() > 0) {
            leg(in.id(), null, "platform_commission", in.commission());
        }
        // Observers (e.g. marketing referral) react after this transaction commits; they can never fail the payment.
        events.publishEvent(new OrderPaid(in.orderId()));
    }

    // Normalized callbacks describe an already confirmed transfer allocation or final acquiring
    // cost. They cannot trigger a payout. The intent row is locked by applyWebhook.
    public void receipt(IntentRow in, String kind, Integer amount, String reference, String partner) {
        if (reference == null || reference.isBlank() || reference.length() > 128 || amount == null
                || !recipient(in).toString().equals(partner)) {
            throw invalidState("Receipt requires an operation reference, matching recipient and amount");
        }
        var prior = settlements.repeatsReceipt(in.id(), amount, in.provider(), kind, reference);
        if (prior.isPresent()) {
            if (!prior.get()) throw invalidState("Inconsistent provider receipt");
            return;
        }
        int original = settlements.capturedPayable(in.id())
                .orElseThrow(() -> invalidState("Receipt before capture"));
        if (kind.equals("transfer")) {
            long transferred = settlements.transferred(in.id());
            // A late notification may arrive after a refund. Preserve that debt explicitly.
            if (amount <= 0 || amount > original - transferred) throw invalidState("Transfer exceeds capture");
        }
        int inserted = settlements.addReceipt(in.provider(), reference, in.id(), kind, amount);
        if (inserted != 1) throw invalidState("Conflicting receipt");
    }
}
