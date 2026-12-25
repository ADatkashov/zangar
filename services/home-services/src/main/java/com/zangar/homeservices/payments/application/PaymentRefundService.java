package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.SettlementLedger;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

@Service
public class PaymentRefundService {
    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;

    PaymentRefundService(JdbcClient jdbc, PaymentProvider provider,
            SettlementLedger ledger, PaymentIntentRepository intents) {
        this.jdbc = jdbc;
        this.provider = provider;
        this.ledger = ledger;
        this.intents = intents;
    }

    @Transactional
    public IntentView refund(UUID intentId, Integer amountTenge, UUID key, String actor) {
        return refund(intentId, amountTenge, key, actor, null, null);
    }

    /** {@code reason} and {@code disputeId} are written with the event: payment history is append-only. */
    @Transactional
    public IntentView refund(UUID intentId, Integer amountTenge, UUID key, String actor, String reason, UUID disputeId) {
        IntentRow in = jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id FOR UPDATE")
                .param("id", intentId).query(IntentRow::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (key != null) {
            var prior = jdbc.sql("""
                    SELECT coalesce((payload->>'requested')::integer, -1)
                    FROM payment_event WHERE intent_id = :id AND refund_key = :key
                    """).param("id", intentId).param("key", key).query(Integer.class).optional();
            if (prior.isPresent()) {
                if (prior.get() != (amountTenge == null ? -1 : amountTenge.intValue()))
                    throw invalidState("Refund key reused with a different amount");
                return intents.viewById(intentId);
            }
        }
        if (PaymentModes.DIRECT.equals(in.mode())) {
            throw invalidState("Money of a direct payment is returned by the business; record a return instead");
        }
        if (!"succeeded".equals(in.status()) && !"partially_refunded".equals(in.status())) {
            throw invalidState("Only a succeeded payment can be refunded");
        }
        int remaining = in.amount() - in.refunded();
        int amount = amountTenge == null ? remaining : amountTenge;
        if (amount < 1 || amount > remaining) {
            throw invalidState("Refund exceeds the charged amount");
        }
        if (!"refunded".equals(provider.refund(in.draft(), amount).status())) throw invalidState("Refund not confirmed");
        int refunded = in.refunded() + amount;
        String status = refunded == in.amount() ? "refunded" : "partially_refunded";
        jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("r", refunded).param("st", status).param("id", intentId).update();
        jdbc.sql("""
                INSERT INTO payment_event(id, intent_id, type, refund_key, payload)
                VALUES (:id, :intent, 'payment.refunded', :key,
                        jsonb_strip_nulls(jsonb_build_object('reason', CAST(:reason AS text), 'disputeId', CAST(:dispute AS text)))
                        || jsonb_build_object('provider', CAST(:provider AS text), 'amountTenge', CAST(:amount AS integer),
                                           'requested', CAST(:requested AS integer), 'actor', CAST(:actor AS text)))
                """).param("id", UUID.randomUUID()).param("intent", intentId).param("key", key)
                .param("provider", provider.id()).param("amount", amount).param("requested", amountTenge)
                .param("actor", actor).param("reason", reason).param("dispute", disputeId == null ? null : disputeId.toString()).update();
        ledger.reverseSettlement(in, amount);
        return intents.viewById(intentId);
    }
}
