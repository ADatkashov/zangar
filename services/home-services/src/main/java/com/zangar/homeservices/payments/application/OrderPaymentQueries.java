package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.application.DirectPaymentViews.MethodOption;
import com.zangar.homeservices.payments.application.DirectPaymentViews.OrderPayment;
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

/** The payment of one order as the business side (company or its specialist) sees it. */
@Service
public class OrderPaymentQueries {
    private final OrderMoneyRepository orders;
    private final PaymentModes modes;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;
    private final PaymentSettingsRepository settings;
    private final DirectReturns returns;

    public OrderPaymentQueries(OrderMoneyRepository orders, PaymentModes modes, PaymentIntentRepository intents,
                               PaymentEventRepository events, PaymentSettingsRepository settings, DirectReturns returns) {
        this.orders = orders;
        this.modes = modes;
        this.intents = intents;
        this.events = events;
        this.settings = settings;
        this.returns = returns;
    }

    /** {@code authorised} is the caller's right to confirm, decided by the caller. */
    @Transactional(readOnly = true)
    public OrderPayment orderPayment(UUID orderId, String actor, boolean authorised, boolean withHistory) {
        OrderMoney order = orders.of(orderId, false);
        IntentView payment = intents.latest(orderId).orElse(null);
        boolean open = payment != null && PaymentModes.DIRECT.equals(payment.mode())
                && ("created".equals(payment.status()) || "processing".equals(payment.status()));
        boolean startable = order.blockedReason() == null && modes.direct()
                && (payment == null || List.of("cancelled", "failed").contains(payment.status()));
        boolean canConfirm = authorised && !order.consumer().equals(actor) && !order.paid() && (open || startable);
        boolean fromPayment = payment != null && (open || order.paid());
        Integer amount = fromPayment ? Integer.valueOf(payment.amountTenge()) : order.amount();
        int discount = fromPayment ? payment.discountTenge() : order.discount();
        String promoCode = fromPayment ? payment.promoCode() : order.promoCode();
        var methods = settings.enabledMethods(order.partnerId()).stream().map(MethodOption::kind).toList();
        return new OrderPayment(modes.mode(), orderId, amount, order.blockedReason() == null, canConfirm, methods, payment,
                withHistory ? returns.ofOrder(orderId) : List.of(),
                withHistory && payment != null ? events.history(payment.id()) : List.of(),
                amount == null ? null : amount + discount, discount, promoCode);
    }
}
