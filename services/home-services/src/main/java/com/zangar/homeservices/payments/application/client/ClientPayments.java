package com.zangar.homeservices.payments.application.client;

import com.zangar.homeservices.payments.application.DirectPayments;
import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.SettlementLedger;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Created;
import com.zangar.homeservices.payments.domain.Commission;
import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderMoney;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.CommissionRuleRepository;
import com.zangar.homeservices.payments.infrastructure.NonePaymentProvider;
import com.zangar.homeservices.payments.infrastructure.OrderMoneyRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.SettlementRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/**
 * Payment lifecycle over the provider seam: intents are created only for the owner's completed,
 * completion-confirmed order, for the server-computed amount (approved estimate total, else the fixed
 * price snapshot). Money movement itself is the provider's job; every transition appends an event.
 */
@Service
public class ClientPayments {
    private static final Set<String> SCENARIOS = Set.of("declined", "pending", "timeout");

    private final PaymentProvider provider;
    private final int commissionBps;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;
    private final OrderMoneyRepository orders;
    private final CommissionRuleRepository rules;
    private final SettlementRepository settlements;
    private final ClientPaymentMethods cards;
    private final PaymentModes modes;
    private final DirectPayments direct;

    ClientPayments(PaymentProvider provider, @Value("${zangar.payments.commission-bps:0}") int commissionBps,
                   SettlementLedger ledger, PaymentIntentRepository intents, PaymentEventRepository events,
                   OrderMoneyRepository orders, CommissionRuleRepository rules, SettlementRepository settlements,
                   ClientPaymentMethods cards, PaymentModes modes, DirectPayments direct) {
        if (commissionBps < 0 || commissionBps > 10_000) {
            throw new IllegalStateException("zangar.payments.commission-bps must be between 0 and 10000");
        }
        this.provider = provider;
        this.commissionBps = commissionBps;
        this.ledger = ledger;
        this.intents = intents;
        this.events = events;
        this.orders = orders;
        this.rules = rules;
        this.settlements = settlements;
        this.cards = cards;
        this.modes = modes;
        this.direct = direct;
    }

    private static String jsonValue(String v) {
        return v == null ? "null" : "\"" + v.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }

    private void requireProvider() {
        if ("none".equals(provider.id())) throw NonePaymentProvider.unavailable();
    }

    @Transactional
    public Created createIntent(String consumer, UUID orderId, String idempotencyKey, String method) {
        if (!modes.direct()) requireProvider();
        String key = idempotencyKey == null || idempotencyKey.isBlank() ? null : idempotencyKey.strip();
        orders.lockOwned(orderId, consumer);
        if (key != null) {
            intents.lockKey(consumer + "/" + key);
            Optional<IntentView> replay = intents.replay(consumer, key);
            if (replay.isPresent()) {
                if (!orderId.equals(replay.get().orderId())) throw invalidState("Payment key belongs to another order");
                return new Created(replay.get(), false);
            }
        }
        OrderMoney order = orders.of(orderId, false);
        if (!order.paid()) order.requirePayable();
        Optional<IntentView> active = intents.active(orderId);
        if (active.isPresent() && !(modes.direct() && direct.dropTestIntent(active.get()))) {
            return new Created(PaymentModes.DIRECT.equals(active.get().mode())
                    ? direct.changeMethod(order, active.get(), method) : active.get(), false);
        }
        if (order.paid()) throw invalidState("Order already paid");
        if (modes.direct()) {
            return new Created(intents.viewById(direct.open(order, method, "consumer", consumer, key)), true);
        }
        int amount = order.amount();
        UUID id = UUID.randomUUID();
        // Commission is snapshot on the intent at creation: later config changes never rewrite history.
        var rate = rules.resolve(orderId, commissionBps);
        int commission = Commission.commissionFor(amount, rate.bps());
        var draft = new PaymentProvider.IntentDraft(id, orderId, consumer, amount, commission);
        PaymentProvider.Outcome outcome = provider.create(draft);
        intents.insertOnline(draft, provider.id(), outcome.providerRef(), key, rate.bps(), settlements.partnerOf(orderId), rate.revision(),
                order.discount(), order.promoCode());
        events.event(id, "payment.created", "{\"provider\":" + jsonValue(provider.id()) + ",\"amountTenge\":" + amount + "}");
        return new Created(intents.viewById(id), true);
    }

    private IntentRow owned(String consumer, UUID intentId) {
        return intents.ownedIntent(consumer, intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    @Transactional
    public IntentView confirm(String consumer, UUID intentId, UUID methodId, String scenario) {
        if (scenario != null && !SCENARIOS.contains(scenario)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown scenario");
        }
        IntentRow in = owned(consumer, intentId);
        if (PaymentModes.DIRECT.equals(in.mode())) throw invalidState("A direct payment is confirmed by the business");
        requireProvider();
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be confirmed in its current state");
        }
        var method = cards.chargeable(consumer, methodId);
        PaymentProvider.Outcome outcome = provider.confirm(new PaymentProvider.ConfirmRequest(in.draft(), method.brand(), method.last4(), scenario));
        intents.updateStatus(intentId, outcome.status());
        events.event(intentId, "payment." + outcome.status(),
                "{\"provider\":" + jsonValue(provider.id()) + ",\"code\":" + jsonValue(outcome.code()) + ",\"scenario\":" + jsonValue(scenario) + "}");
        if ("succeeded".equals(outcome.status())) ledger.recordSettlement(in);
        return intents.viewById(intentId);
    }

    @Transactional
    public IntentView cancel(String consumer, UUID intentId) {
        IntentRow in = owned(consumer, intentId);
        if (PaymentModes.DIRECT.equals(in.mode())) return direct.cancel(in, consumer);
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be cancelled in its current state");
        }
        PaymentProvider.Outcome outcome = provider.cancel(in.draft());
        intents.updateStatus(intentId, outcome.status());
        events.event(intentId, "payment.cancelled", "{\"provider\":" + jsonValue(provider.id()) + "}");
        return intents.viewById(intentId);
    }

    @Transactional(readOnly = true)
    public List<IntentView> mine(String consumer) {
        return intents.mine(consumer);
    }

    @Transactional(readOnly = true)
    public IntentView orderPayment(String consumer, UUID orderId) {
        return intents.orderPayment(consumer, orderId);
    }
}
