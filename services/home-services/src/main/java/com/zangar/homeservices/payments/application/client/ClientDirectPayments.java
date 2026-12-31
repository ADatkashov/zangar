package com.zangar.homeservices.payments.application.client;

import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Config;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Detail;
import com.zangar.homeservices.payments.application.client.ClientPaymentViews.Options;
import com.zangar.homeservices.payments.domain.OrderMoney;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.OrderMoneyRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentSettingsRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** The client's screens of a direct payment; every operation is scoped to the client's own order or payment. */
@Service
public class ClientDirectPayments {
    private final OrderMoneyRepository orders;
    private final PaymentModes modes;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;
    private final PaymentSettingsRepository settings;
    private final DirectReturns returns;

    public ClientDirectPayments(OrderMoneyRepository orders, PaymentModes modes, PaymentIntentRepository intents,
                                PaymentEventRepository events, PaymentSettingsRepository settings, DirectReturns returns) {
        this.orders = orders;
        this.modes = modes;
        this.intents = intents;
        this.events = events;
        this.settings = settings;
        this.returns = returns;
    }

    public Config config() {
        return new Config(modes.mode(), !modes.direct() && !"none".equals(modes.provider()));
    }

    @Transactional(readOnly = true)
    public Options options(String consumer, UUID orderId) {
        OrderMoney order = orders.of(orderId, false);
        if (!order.consumer().equals(consumer)) throw notFound("booking_not_found", "Booking request not found");
        String blocked = order.blockedReason();
        return new Options(modes.mode(), orderId, order.amount(), "KZT", blocked == null, blocked, order.partnerName(),
                modes.direct() ? settings.enabledMethods(order.partnerId()) : List.of(),
                order.gross(), order.discount(), order.promoCode(), order.promoCodes() && !order.paid());
    }

    @Transactional(readOnly = true)
    public Detail detail(String consumer, UUID intentId) {
        if (!intents.ownedBy(intentId, consumer)) throw notFound("payment_not_found", "Payment not found");
        return new Detail(intents.viewById(intentId), events.history(intentId), returns.of(intentId));
    }

    @Transactional
    public Detail confirmReturn(String consumer, UUID intentId, UUID returnId) {
        ownReturn(consumer, intentId, returnId);
        returns.confirm(returnId, "consumer", consumer, null);
        return detail(consumer, intentId);
    }

    @Transactional
    public Detail rejectReturn(String consumer, UUID intentId, UUID returnId, String reason) {
        ownReturn(consumer, intentId, returnId);
        returns.reject(returnId, consumer, reason);
        return detail(consumer, intentId);
    }

    private void ownReturn(String consumer, UUID intentId, UUID returnId) {
        detail(consumer, intentId);
        if (!returns.get(returnId).intentId().equals(intentId)) throw notFound("payment_return_not_found", "Return not found");
    }
}
