package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Posts settlement entries under the caller's intent lock and transaction. */
@Service
public class SettlementLedger {
    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final ApplicationEventPublisher events;

    public SettlementLedger(JdbcClient jdbc, PaymentProvider provider, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.provider = provider;
        this.events = events;
    }

    /** Platform commission for an intent: bps of the order amount, half-up to whole tenge. */
    public static int commissionFor(int amountTenge, int commissionBps) {
        return (int) (((long) amountTenge * commissionBps + 5_000) / 10_000);
    }

    public UUID partnerOf(UUID orderId) {
        return jdbc.sql("SELECT partner_id FROM booking_request WHERE id = :id")
                .param("id", orderId).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    private UUID recipient(IntentRow in) {
        return in.partner() == null ? partnerOf(in.orderId()) : in.partner();
    }

    public void reverseSettlement(IntentRow in, int amount) {
        int before = in.amount() - in.refunded();
        int reversal = in.bps() == null ? 0 :
                commissionFor(before, in.bps()) - commissionFor(before - amount, in.bps());
        if (amount > reversal) settlementLeg(in.id(), recipient(in), "partner_clawback", amount - reversal);
        if (reversal > 0) settlementLeg(in.id(), null, "commission_reversal", reversal);
    }

    private void settlementLeg(UUID intentId, UUID partnerId, String kind, int amountTenge) {
        jdbc.sql("INSERT INTO payment_settlement(id, intent_id, partner_id, kind, amount_tenge, provider) VALUES (:id, :intent, :partner, :kind, :amount, :provider)")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("partner", partnerId)
                .param("kind", kind).param("amount", amountTenge).param("provider", provider.id()).update();
    }

    /**
     * Records the settlement legs for a newly succeeded intent, once: the partner's payable leg (the
     * order amount) and, when configured, the platform commission leg. Simulated accounting only --
     * a real payout is executed by the PSP/bank outside this ledger (see PAYMENTS.md).
     */
    public void recordSettlement(IntentRow in) {
        boolean exists = jdbc.sql("SELECT 1 FROM payment_settlement WHERE intent_id = :i AND kind = 'partner_payable'")
                .param("i", in.id()).query(Integer.class).optional().isPresent();
        if (exists) return;
        settlementLeg(in.id(), recipient(in), "partner_payable", in.amount() - (in.bps() == null ? 0 : in.commission()));
        if (in.commission() > 0) {
            settlementLeg(in.id(), null, "platform_commission", in.commission());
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
        var prior = jdbc.sql("""
                SELECT intent_id=:id AND amount_tenge=:amount FROM payment_receipt
                WHERE provider=:provider AND kind=:kind AND operation_ref=:ref
                """).param("id",in.id()).param("amount",amount).param("provider",in.provider())
                .param("kind",kind).param("ref",reference).query(Boolean.class).optional();
        if (prior.isPresent()) {
            if (!prior.get()) throw invalidState("Inconsistent provider receipt");
            return;
        }
        int original = jdbc.sql("""
                SELECT amount_tenge FROM payment_settlement WHERE intent_id=:id AND kind='partner_payable'
                """).param("id",in.id()).query(Integer.class).optional()
                .orElseThrow(() -> invalidState("Receipt before capture"));
        if (kind.equals("transfer")) {
            long transferred = jdbc.sql("""
                    SELECT coalesce(sum(amount_tenge),0) FROM payment_receipt WHERE intent_id=:id AND kind='transfer'
                    """).param("id",in.id()).query(Long.class).single();
            // A late notification may arrive after a refund. Preserve that debt explicitly.
            if (amount <= 0 || amount > original - transferred) throw invalidState("Transfer exceeds capture");
        }
        int inserted = jdbc.sql("""
                INSERT INTO payment_receipt(provider,operation_ref,intent_id,kind,amount_tenge)
                VALUES (:provider,:ref,:id,:kind,:amount) ON CONFLICT DO NOTHING
                """).param("provider",in.provider()).param("ref",reference).param("id",in.id())
                .param("kind",kind).param("amount",amount).update();
        if (inserted != 1) throw invalidState("Conflicting receipt");
    }
}
